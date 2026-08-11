#define _POSIX_C_SOURCE 200809L
#include <cairo.h>
#include <curl/curl.h>
#include <errno.h>
#include <fcntl.h>
#include <json-c/json.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <unistd.h>

#define APP_ROOT "/home/root/xovi/exthome/appload/inkling"
#define CONFIG_DIR "/home/root/.config/inkling"
#define DATA_DIR "/home/root/.local/share/inkling"
#define KEY_PATH CONFIG_DIR "/openai-api-key"
#define PROMPT_PATH APP_ROOT "/prompt.txt"
#define CANVAS_PATH DATA_DIR "/canvas.json"
#define REPLY_PATH DATA_DIR "/latest-reply"
#define CONVERSATION_PATH DATA_DIR "/conversation-id"
#define SAFETY_PATH DATA_DIR "/safety-id"
#define TIER_PATH DATA_DIR "/last-service-tier"
#define STATS_PATH DATA_DIR "/conversation-stats.json"
#define SETTINGS_PATH DATA_DIR "/settings.json"
#define PENDING_CONVERSATION_PATH DATA_DIR "/pending-reset-conversation"
#define PENDING_LINE_PATH DATA_DIR "/pending-reset-line"
#define API_BASE "https://api.openai.com/v1"
#define DEFAULT_MODEL "gpt-5.6-luna"
#define MAX_MESSAGE (16U * 1024U * 1024U)
#define MAX_IMAGE (8U * 1024U * 1024U)
#define MAX_RESPONSE (16U * 1024U * 1024U)
#define MAX_PROMPT 16384U
#define CONTEXT_LIMIT 128000U
#define COMPACT_THRESHOLD 120000U

#define MSG_PERSIST 1U
#define MSG_SUBMIT 2U
#define MSG_REQUEST_STATUS 3U
#define MSG_REQUEST_COMPACT 4U
#define MSG_REQUEST_CLEAR_CONVERSATION 5U
#define MSG_REQUEST_PROMPT 6U
#define MSG_UPDATE_SETTINGS 7U
#define MSG_STATE 101U
#define MSG_REPLY 102U
#define MSG_STATUS 103U
#define MSG_ERROR 104U
#define MSG_CLEAR_CANVAS 105U
#define MSG_DRAW_VECTOR 106U
#define MSG_STATS 107U
#define MSG_COMPACTED 108U
#define MSG_CONVERSATION_CLEARED 109U
#define MSG_PROMPT 110U
#define MSG_SYSTEM_TERMINATE UINT32_MAX
#define MSG_SYSTEM_NEW_COORDINATOR (UINT32_MAX - 1U)

struct header { uint32_t type; uint32_t length; };
struct buffer { char *data; size_t length; size_t capacity; };
enum worker_operation { WORK_TURN, WORK_FINISH_RESET, WORK_STATUS, WORK_COMPACT, WORK_CLEAR_CONVERSATION };
struct worker_input { unsigned long revision; enum worker_operation operation; };
struct conversation_stats {
    unsigned long turns;
    unsigned long compactions;
    unsigned long context_tokens;
    char service_tier[32];
};
struct app_settings { char model[32]; char service_tier[16]; };
enum action_type { ACTION_NONE, ACTION_CLEAR, ACTION_DRAW };
struct model_action { enum action_type type; char *call_id; char *drawing; };

static int socket_fd = -1;
static volatile int stopping = 0;
static pthread_mutex_t send_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t worker_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_t worker_thread;
static int worker_started = 0;
static int worker_busy = 0;
static struct app_settings current_settings = { DEFAULT_MODEL, "fast" };

static void secure_zero(char *value, size_t length) {
    volatile unsigned char *cursor = (volatile unsigned char *)value;
    while (length--) *cursor++ = 0;
}

static void send_message(uint32_t type, const char *text) {
    size_t length = text ? strlen(text) : 0;
    struct header message;
    if (length > UINT32_MAX) return;
    message.type = type;
    message.length = (uint32_t)length;
    pthread_mutex_lock(&send_lock);
    if (socket_fd >= 0 && send(socket_fd, &message, sizeof(message), MSG_NOSIGNAL) == (ssize_t)sizeof(message) && length)
        (void)send(socket_fd, text, length, MSG_NOSIGNAL);
    pthread_mutex_unlock(&send_lock);
}

static int ensure_directory(const char *path, mode_t mode) {
    struct stat metadata;
    if (mkdir(path, mode) && errno != EEXIST) return -1;
    if (lstat(path, &metadata) || !S_ISDIR(metadata.st_mode) || metadata.st_uid != 0) return -1;
    return chmod(path, mode);
}

static int make_directories(void) {
    return ensure_directory("/home/root/.config", 0700) ||
           ensure_directory(CONFIG_DIR, 0700) ||
           ensure_directory("/home/root/.local", 0700) ||
           ensure_directory("/home/root/.local/share", 0700) ||
           ensure_directory(DATA_DIR, 0700) ? -1 : 0;
}

static char *read_file(const char *path, size_t maximum, size_t *length_out) {
    struct stat metadata;
    FILE *file;
    char *contents;
    size_t length;
    if (lstat(path, &metadata) || !S_ISREG(metadata.st_mode) || metadata.st_size < 0 || (size_t)metadata.st_size > maximum) return NULL;
    file = fopen(path, "rb");
    if (!file) return NULL;
    contents = malloc((size_t)metadata.st_size + 1U);
    if (!contents) { fclose(file); return NULL; }
    length = fread(contents, 1, (size_t)metadata.st_size, file);
    if (ferror(file)) { fclose(file); free(contents); return NULL; }
    if (fclose(file)) { free(contents); return NULL; }
    contents[length] = '\0';
    if (length_out) *length_out = length;
    return contents;
}

static int write_atomic(const char *path, const char *contents, size_t length) {
    char temporary[512];
    int descriptor;
    size_t written = 0;
    snprintf(temporary, sizeof(temporary), "%s.tmp.%ld", path, (long)getpid());
    descriptor = open(temporary, O_WRONLY | O_CREAT | O_EXCL, 0600);
    if (descriptor < 0) return -1;
    while (written < length) {
        ssize_t count = write(descriptor, contents + written, length - written);
        if (count <= 0) { close(descriptor); unlink(temporary); return -1; }
        written += (size_t)count;
    }
    if (fsync(descriptor)) {
        close(descriptor);
        unlink(temporary);
        return -1;
    }
    if (close(descriptor) || rename(temporary, path)) { unlink(temporary); return -1; }
    return 0;
}

static int valid_model(const char *model) {
    return model && (!strcmp(model, "gpt-5.6-luna") || !strcmp(model, "gpt-5.6-terra") ||
                     !strcmp(model, "gpt-5.6-sol"));
}

static int valid_service_tier(const char *tier) {
    return tier && (!strcmp(tier, "normal") || !strcmp(tier, "fast"));
}

static const char *api_service_tier(void) {
    return !strcmp(current_settings.service_tier, "fast") ? "fast" : "auto";
}

static const char *display_service_tier(void) {
    return !strcmp(current_settings.service_tier, "fast") ? "fast/priority" : "normal";
}

static int parse_settings(const char *contents, struct app_settings *settings) {
    json_object *root = contents ? json_tokener_parse(contents) : NULL, *model = NULL, *tier = NULL;
    const char *model_text, *tier_text;
    if (!root || json_object_get_type(root) != json_type_object ||
        !json_object_object_get_ex(root, "model", &model) || json_object_get_type(model) != json_type_string ||
        !json_object_object_get_ex(root, "service_tier", &tier) || json_object_get_type(tier) != json_type_string) {
        if (root) json_object_put(root);
        return -1;
    }
    model_text = json_object_get_string(model);
    tier_text = json_object_get_string(tier);
    if (!valid_model(model_text) || !valid_service_tier(tier_text)) { json_object_put(root); return -1; }
    snprintf(settings->model, sizeof(settings->model), "%s", model_text);
    snprintf(settings->service_tier, sizeof(settings->service_tier), "%s", tier_text);
    json_object_put(root);
    return 0;
}

static void load_settings(void) {
    size_t length = 0;
    char *contents = read_file(SETTINGS_PATH, 1024U, &length);
    struct app_settings loaded = { DEFAULT_MODEL, "fast" };
    if (contents && length && !parse_settings(contents, &loaded)) current_settings = loaded;
    else {
        snprintf(current_settings.model, sizeof(current_settings.model), "%s", DEFAULT_MODEL);
        snprintf(current_settings.service_tier, sizeof(current_settings.service_tier), "%s", "fast");
    }
    free(contents);
}

static int save_settings(const struct app_settings *settings) {
    json_object *root = json_object_new_object();
    const char *contents;
    int result;
    if (!root) return -1;
    json_object_object_add(root, "model", json_object_new_string(settings->model));
    json_object_object_add(root, "service_tier", json_object_new_string(settings->service_tier));
    contents = json_object_to_json_string_ext(root, JSON_C_TO_STRING_PLAIN);
    result = write_atomic(SETTINGS_PATH, contents, strlen(contents));
    json_object_put(root);
    return result;
}

static void load_stats(struct conversation_stats *stats) {
    size_t length = 0;
    char *contents = read_file(STATS_PATH, 4096U, &length);
    char *saved_tier = NULL;
    json_object *root = contents ? json_tokener_parse(contents) : NULL, *field = NULL;
    int has_tier = 0;
    memset(stats, 0, sizeof(*stats));
    snprintf(stats->service_tier, sizeof(stats->service_tier), "%s", "not yet observed");
    if (root && json_object_get_type(root) == json_type_object) {
        if (json_object_object_get_ex(root, "turns", &field)) stats->turns = (unsigned long)json_object_get_int64(field);
        if (json_object_object_get_ex(root, "compactions", &field)) stats->compactions = (unsigned long)json_object_get_int64(field);
        if (json_object_object_get_ex(root, "context_tokens", &field)) stats->context_tokens = (unsigned long)json_object_get_int64(field);
        if (json_object_object_get_ex(root, "service_tier", &field) && json_object_get_type(field) == json_type_string) {
            snprintf(stats->service_tier, sizeof(stats->service_tier), "%s", json_object_get_string(field));
            has_tier = 1;
        }
    }
    if (!has_tier) {
        saved_tier = read_file(TIER_PATH, sizeof(stats->service_tier) - 1U, &length);
        if (saved_tier && length) snprintf(stats->service_tier, sizeof(stats->service_tier), "%s", saved_tier);
    }
    if (stats->context_tokens > CONTEXT_LIMIT) stats->context_tokens = CONTEXT_LIMIT;
    if (root) json_object_put(root);
    free(contents);
    free(saved_tier);
}

static int save_stats(const struct conversation_stats *stats) {
    json_object *root = json_object_new_object();
    const char *contents;
    int result;
    json_object_object_add(root, "turns", json_object_new_int64((int64_t)stats->turns));
    json_object_object_add(root, "compactions", json_object_new_int64((int64_t)stats->compactions));
    json_object_object_add(root, "context_tokens", json_object_new_int64((int64_t)stats->context_tokens));
    json_object_object_add(root, "service_tier", json_object_new_string(stats->service_tier));
    contents = json_object_to_json_string_ext(root, JSON_C_TO_STRING_PLAIN);
    result = write_atomic(STATS_PATH, contents, strlen(contents));
    json_object_put(root);
    return result;
}

static void send_stats(const struct conversation_stats *stats) {
    json_object *root = json_object_new_object();
    char model[48];
    snprintf(model, sizeof(model), "openai/%s", current_settings.model);
    json_object_object_add(root, "model", json_object_new_string(model));
    json_object_object_add(root, "context_tokens", json_object_new_int64((int64_t)stats->context_tokens));
    json_object_object_add(root, "context_limit", json_object_new_int(CONTEXT_LIMIT));
    json_object_object_add(root, "service_tier", json_object_new_string(display_service_tier()));
    json_object_object_add(root, "last_service_tier", json_object_new_string(stats->service_tier));
    json_object_object_add(root, "compactions", json_object_new_int64((int64_t)stats->compactions));
    json_object_object_add(root, "turns", json_object_new_int64((int64_t)stats->turns));
    send_message(MSG_STATS, json_object_to_json_string_ext(root, JSON_C_TO_STRING_PLAIN));
    json_object_put(root);
}

static int valid_identifier(const char *value) {
    size_t index, length = value ? strlen(value) : 0;
    if (length < 8 || length > 240) return 0;
    for (index = 0; index < length; index++) {
        char c = value[index];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '_' || c == '-')) return 0;
    }
    return 1;
}

static int read_key(char key[512]) {
    struct stat metadata;
    FILE *file;
    size_t length;
    if (lstat(KEY_PATH, &metadata) || !S_ISREG(metadata.st_mode) || metadata.st_uid != 0 || (metadata.st_mode & 077)) return -1;
    file = fopen(KEY_PATH, "r");
    if (!file) return -1;
    length = fread(key, 1, 511, file);
    fclose(file);
    while (length && (key[length - 1] == '\n' || key[length - 1] == '\r')) length--;
    key[length] = '\0';
    return length >= 32 ? 0 : -1;
}

static size_t append_response(void *contents, size_t size, size_t count, void *user) {
    struct buffer *target = user;
    size_t bytes = size * count, needed;
    char *next;
    if (count && bytes / count != size) return 0;
    needed = target->length + bytes + 1U;
    if (needed > MAX_RESPONSE) return 0;
    if (needed > target->capacity) {
        size_t capacity = target->capacity ? target->capacity : 4096;
        while (capacity < needed) capacity *= 2;
        next = realloc(target->data, capacity);
        if (!next) return 0;
        target->data = next;
        target->capacity = capacity;
    }
    memcpy(target->data + target->length, contents, bytes);
    target->length += bytes;
    target->data[target->length] = '\0';
    return bytes;
}

static int api_request(const char *path, const char *method, const char *body,
                       const char *key, struct buffer *response, long *status) {
    CURL *curl = curl_easy_init();
    struct curl_slist *headers = NULL;
    char authorization[560], url[512];
    CURLcode result;
    if (!curl) return -1;
    snprintf(url, sizeof(url), "%s%s", API_BASE, path);
    snprintf(authorization, sizeof(authorization), "Authorization: Bearer %s", key);
    headers = curl_slist_append(headers, authorization);
    headers = curl_slist_append(headers, "Content-Type: application/json");
    curl_easy_setopt(curl, CURLOPT_URL, url);
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, append_response);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, response);
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, 10L);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 90L);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(curl, CURLOPT_PROTOCOLS_STR, "https");
    curl_easy_setopt(curl, CURLOPT_REDIR_PROTOCOLS_STR, "https");
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 1L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 2L);
    curl_easy_setopt(curl, CURLOPT_CAINFO, "/etc/ssl/certs/ca-certificates.crt");
    curl_easy_setopt(curl, CURLOPT_USERAGENT, "Inkling/0.1");
    curl_easy_setopt(curl, CURLOPT_HTTP_VERSION, CURL_HTTP_VERSION_1_1);
    if (method) curl_easy_setopt(curl, CURLOPT_CUSTOMREQUEST, method);
    if (body) {
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, body);
        curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, (long)strlen(body));
    }
    result = curl_easy_perform(curl);
    *status = 0;
    if (result == CURLE_OK) curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, status);
    curl_slist_free_all(headers);
    curl_easy_cleanup(curl);
    secure_zero(authorization, sizeof(authorization));
    return result == CURLE_OK ? 0 : -1;
}

static char *base64_encode(const unsigned char *input, size_t length) {
    static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    size_t output_length = 4U * ((length + 2U) / 3U), source = 0, target = 0;
    char *output = malloc(output_length + 1U);
    if (!output) return NULL;
    while (source < length) {
        uint32_t first = source < length ? input[source++] : 0;
        uint32_t second = source < length ? input[source++] : 0;
        uint32_t third = source < length ? input[source++] : 0;
        uint32_t value = (first << 16) | (second << 8) | third;
        output[target++] = alphabet[(value >> 18) & 63U];
        output[target++] = alphabet[(value >> 12) & 63U];
        output[target++] = alphabet[(value >> 6) & 63U];
        output[target++] = alphabet[value & 63U];
    }
    if (length % 3U) output[output_length - 1U] = '=';
    if (length % 3U == 1U) output[output_length - 2U] = '=';
    output[output_length] = '\0';
    return output;
}

static int random_identifier(char output[41]) {
    unsigned char bytes[16];
    int descriptor = open("/dev/urandom", O_RDONLY);
    size_t index;
    if (descriptor < 0 || read(descriptor, bytes, sizeof(bytes)) != (ssize_t)sizeof(bytes)) { if (descriptor >= 0) close(descriptor); return -1; }
    close(descriptor);
    memcpy(output, "inkling-", 8);
    for (index = 0; index < sizeof(bytes); index++) snprintf(output + 8 + index * 2, 3, "%02x", bytes[index]);
    return 0;
}

static char *safety_identifier(void) {
    size_t length = 0;
    char *saved = read_file(SAFETY_PATH, 80, &length);
    char generated[41];
    if (saved && length >= 16) return saved;
    free(saved);
    if (random_identifier(generated) || write_atomic(SAFETY_PATH, generated, strlen(generated))) return NULL;
    return strdup(generated);
}

static int save_canvas(const char *contents, size_t length) {
    json_object *parsed;
    const char *normalized;
    int result;
    if (!contents || !length || length > MAX_MESSAGE) return -1;
    parsed = json_tokener_parse(contents);
    if (!parsed || json_object_get_type(parsed) != json_type_object) { if (parsed) json_object_put(parsed); return -1; }
    normalized = json_object_to_json_string_ext(parsed, JSON_C_TO_STRING_PLAIN);
    result = write_atomic(CANVAS_PATH, normalized, strlen(normalized));
    json_object_put(parsed);
    return result;
}

static void send_initial_state(void) {
    size_t canvas_length = 0, reply_length = 0;
    char *canvas_text = read_file(CANVAS_PATH, MAX_MESSAGE, &canvas_length);
    char *reply = read_file(REPLY_PATH, MAX_MESSAGE, &reply_length);
    json_object *root = json_object_new_object();
    json_object *canvas = canvas_text ? json_tokener_parse(canvas_text) : NULL;
    if (!canvas || json_object_get_type(canvas) != json_type_object) {
        if (canvas) json_object_put(canvas);
        canvas = json_object_new_object();
    }
    json_object_object_add(root, "canvas", canvas);
    json_object_object_add(root, "reply", json_object_new_string_len(reply ? reply : "", (int)reply_length));
    send_message(MSG_STATE, json_object_to_json_string_ext(root, JSON_C_TO_STRING_PLAIN));
    json_object_put(root);
    free(canvas_text);
    free(reply);
    {
        struct conversation_stats stats;
        load_stats(&stats);
        send_stats(&stats);
    }
}

static int create_conversation(const char *key, char output[241]) {
    struct buffer response = {0};
    long status;
    json_object *root = NULL, *id = NULL;
    int result = -1;
    if (api_request("/conversations", "POST", "{}", key, &response, &status) || status < 200 || status >= 300 || !response.data) goto done;
    root = json_tokener_parse(response.data);
    if (!root || !json_object_object_get_ex(root, "id", &id) || json_object_get_type(id) != json_type_string) goto done;
    if (!valid_identifier(json_object_get_string(id))) goto done;
    snprintf(output, 241, "%s", json_object_get_string(id));
    if (write_atomic(CONVERSATION_PATH, output, strlen(output))) goto done;
    result = 0;
done:
    if (root) json_object_put(root);
    free(response.data);
    return result;
}

static int load_conversation(const char *key, char output[241]) {
    size_t length = 0;
    char *saved = read_file(CONVERSATION_PATH, 240, &length);
    if (saved) {
        while (length && (saved[length - 1] == '\n' || saved[length - 1] == '\r')) saved[--length] = '\0';
        if (valid_identifier(saved)) { snprintf(output, 241, "%s", saved); free(saved); return 0; }
        free(saved);
    }
    return create_conversation(key, output);
}

static int delete_conversation(const char *key, const char *conversation) {
    char path[300];
    struct buffer response = {0};
    long status;
    int result;
    if (!valid_identifier(conversation)) return -1;
    snprintf(path, sizeof(path), "/conversations/%s", conversation);
    result = api_request(path, "DELETE", NULL, key, &response, &status);
    free(response.data);
    return !result && ((status >= 200 && status < 300) || status == 404) ? 0 : -1;
}

static char *read_identifier_file(const char *path) {
    size_t length = 0;
    char *value = read_file(path, 240, &length);
    if (!value) return NULL;
    while (length && (value[length - 1] == '\n' || value[length - 1] == '\r')) value[--length] = '\0';
    if (!valid_identifier(value)) { free(value); return NULL; }
    return value;
}

static int delete_stored_conversations(void) {
    char key[512] = {0};
    char *current = read_identifier_file(CONVERSATION_PATH);
    char *pending = read_identifier_file(PENDING_CONVERSATION_PATH);
    int result = 1;
    if (!current && !pending) {
        puts("Inkling has no stored OpenAI conversation.");
        return 0;
    }
    if (read_key(key)) {
        fputs("Inkling cannot delete its OpenAI conversation without its configured key.\n", stderr);
        goto done;
    }
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK) goto done;
    if ((pending && delete_conversation(key, pending)) ||
        (current && (!pending || strcmp(current, pending)) && delete_conversation(key, current))) {
        curl_global_cleanup();
        fputs("Inkling could not confirm OpenAI conversation deletion; local identifiers were retained.\n", stderr);
        goto done;
    }
    curl_global_cleanup();
    unlink(CONVERSATION_PATH);
    unlink(PENDING_CONVERSATION_PATH);
    unlink(PENDING_LINE_PATH);
    puts("Inkling OpenAI conversation deleted.");
    result = 0;
done:
    secure_zero(key, sizeof(key));
    free(current);
    free(pending);
    return result;
}

static int finish_pending_reset(const char *key) {
    size_t conversation_length = 0, line_length = 0;
    char *conversation = read_file(PENDING_CONVERSATION_PATH, 240, &conversation_length);
    char *line = read_file(PENDING_LINE_PATH, 4096, &line_length);
    if (!conversation || !line) { free(conversation); free(line); return 0; }
    if (delete_conversation(key, conversation)) { free(conversation); free(line); return -1; }
    unlink(CONVERSATION_PATH);
    unlink(PENDING_CONVERSATION_PATH);
    unlink(PENDING_LINE_PATH);
    if (write_atomic(REPLY_PATH, line, line_length)) { free(conversation); free(line); return -1; }
    send_message(MSG_REPLY, line);
    free(conversation);
    free(line);
    return 1;
}

static json_object *forget_tool_definition(void) {
    json_object *tool = json_object_new_object();
    json_object *parameters = json_object_new_object();
    json_object *properties = json_object_new_object();
    json_object *line = json_object_new_object();
    json_object *required = json_object_new_array();
    json_object_object_add(tool, "type", json_object_new_string("function"));
    json_object_object_add(tool, "name", json_object_new_string("forget_everything"));
    json_object_object_add(tool, "description", json_object_new_string("Rarely and permanently forget the shared conversation. The supplied final line is the only visible trace before the next meeting begins fresh."));
    json_object_object_add(tool, "strict", json_object_new_boolean(1));
    json_object_object_add(line, "type", json_object_new_string("string"));
    json_object_object_add(line, "minLength", json_object_new_int(1));
    json_object_object_add(line, "maxLength", json_object_new_int(1000));
    json_object_object_add(properties, "final_line", line);
    json_object_array_add(required, json_object_new_string("final_line"));
    json_object_object_add(parameters, "type", json_object_new_string("object"));
    json_object_object_add(parameters, "properties", properties);
    json_object_object_add(parameters, "required", required);
    json_object_object_add(parameters, "additionalProperties", json_object_new_boolean(0));
    json_object_object_add(tool, "parameters", parameters);
    return tool;
}

static json_object *clear_tool_definition(void) {
    json_object *tool = json_object_new_object();
    json_object *parameters = json_object_new_object();
    json_object_object_add(tool, "type", json_object_new_string("function"));
    json_object_object_add(tool, "name", json_object_new_string("clear_canvas"));
    json_object_object_add(tool, "description", json_object_new_string("Clear every mark from the current canvas while preserving the conversation and latest reply."));
    json_object_object_add(tool, "strict", json_object_new_boolean(1));
    json_object_object_add(parameters, "type", json_object_new_string("object"));
    json_object_object_add(parameters, "properties", json_object_new_object());
    json_object_object_add(parameters, "required", json_object_new_array());
    json_object_object_add(parameters, "additionalProperties", json_object_new_boolean(0));
    json_object_object_add(tool, "parameters", parameters);
    return tool;
}

static json_object *draw_tool_definition(void) {
    static const char *quadrant_names[] = {"top_left", "top_right", "bottom_left", "bottom_right"};
    json_object *tool = json_object_new_object(), *parameters = json_object_new_object();
    json_object *properties = json_object_new_object(), *required = json_object_new_array();
    json_object *quadrant = json_object_new_object(), *quadrant_enum = json_object_new_array();
    json_object *paths = json_object_new_object(), *path = json_object_new_object();
    json_object *point = json_object_new_object(), *point_properties = json_object_new_object();
    json_object *point_required = json_object_new_array(), *x = json_object_new_object(), *y = json_object_new_object();
    size_t index;
    json_object_object_add(tool, "type", json_object_new_string("function"));
    json_object_object_add(tool, "name", json_object_new_string("draw_vector"));
    json_object_object_add(tool, "description", json_object_new_string("Add a small vector drawing to one named quadrant. Coordinates are normalized from 0 to 1 within that quadrant; separate paths create separate pen strokes."));
    json_object_object_add(tool, "strict", json_object_new_boolean(1));
    json_object_object_add(quadrant, "type", json_object_new_string("string"));
    for (index = 0; index < sizeof(quadrant_names) / sizeof(quadrant_names[0]); index++)
        json_object_array_add(quadrant_enum, json_object_new_string(quadrant_names[index]));
    json_object_object_add(quadrant, "enum", quadrant_enum);
    json_object_object_add(x, "type", json_object_new_string("number"));
    json_object_object_add(x, "minimum", json_object_new_double(0.0));
    json_object_object_add(x, "maximum", json_object_new_double(1.0));
    json_object_object_add(y, "type", json_object_new_string("number"));
    json_object_object_add(y, "minimum", json_object_new_double(0.0));
    json_object_object_add(y, "maximum", json_object_new_double(1.0));
    json_object_object_add(point_properties, "x", x);
    json_object_object_add(point_properties, "y", y);
    json_object_array_add(point_required, json_object_new_string("x"));
    json_object_array_add(point_required, json_object_new_string("y"));
    json_object_object_add(point, "type", json_object_new_string("object"));
    json_object_object_add(point, "properties", point_properties);
    json_object_object_add(point, "required", point_required);
    json_object_object_add(point, "additionalProperties", json_object_new_boolean(0));
    json_object_object_add(path, "type", json_object_new_string("array"));
    json_object_object_add(path, "items", point);
    json_object_object_add(path, "minItems", json_object_new_int(1));
    json_object_object_add(path, "maxItems", json_object_new_int(64));
    json_object_object_add(paths, "type", json_object_new_string("array"));
    json_object_object_add(paths, "items", path);
    json_object_object_add(paths, "minItems", json_object_new_int(1));
    json_object_object_add(paths, "maxItems", json_object_new_int(8));
    json_object_object_add(properties, "quadrant", quadrant);
    json_object_object_add(properties, "paths", paths);
    json_object_array_add(required, json_object_new_string("quadrant"));
    json_object_array_add(required, json_object_new_string("paths"));
    json_object_object_add(parameters, "type", json_object_new_string("object"));
    json_object_object_add(parameters, "properties", properties);
    json_object_object_add(parameters, "required", required);
    json_object_object_add(parameters, "additionalProperties", json_object_new_boolean(0));
    json_object_object_add(tool, "parameters", parameters);
    return tool;
}

static void add_context_management(json_object *root) {
    json_object *management = json_object_new_array(), *compaction = json_object_new_object();
    json_object_object_add(compaction, "type", json_object_new_string("compaction"));
    json_object_object_add(compaction, "compact_threshold", json_object_new_int(COMPACT_THRESHOLD));
    json_object_array_add(management, compaction);
    json_object_object_add(root, "context_management", management);
}

static json_object *build_response_request(const char *conversation, const char *prompt,
                                           const char *image_base64, const char *safety_id) {
    json_object *root = json_object_new_object();
    json_object *reasoning = json_object_new_object();
    json_object *input = json_object_new_array();
    json_object *message = json_object_new_object();
    json_object *content = json_object_new_array();
    json_object *context = json_object_new_object();
    json_object *image = json_object_new_object();
    json_object *tools = json_object_new_array();
    size_t prefix_length = strlen("data:image/png;base64,"), image_length = strlen(image_base64);
    char *data_url = malloc(prefix_length + image_length + 1U);
    if (!data_url) { json_object_put(root); return NULL; }
    memcpy(data_url, "data:image/png;base64,", prefix_length);
    memcpy(data_url + prefix_length, image_base64, image_length + 1U);
    json_object_object_add(root, "model", json_object_new_string(current_settings.model));
    json_object_object_add(reasoning, "effort", json_object_new_string("low"));
    json_object_object_add(root, "reasoning", reasoning);
    json_object_object_add(root, "service_tier", json_object_new_string(api_service_tier()));
    json_object_object_add(root, "conversation", json_object_new_string(conversation));
    json_object_object_add(root, "instructions", json_object_new_string(prompt));
    json_object_object_add(root, "max_output_tokens", json_object_new_int(320));
    json_object_object_add(root, "safety_identifier", json_object_new_string(safety_id));
    add_context_management(root);
    json_object_object_add(context, "type", json_object_new_string("input_text"));
    json_object_object_add(context, "text", json_object_new_string("This image is the user's complete current canvas. It may preserve marks you have seen before and include new changes. Respond only to the user, following your instructions."));
    json_object_object_add(image, "type", json_object_new_string("input_image"));
    json_object_object_add(image, "image_url", json_object_new_string(data_url));
    json_object_object_add(image, "detail", json_object_new_string("original"));
    free(data_url);
    json_object_array_add(content, context);
    json_object_array_add(content, image);
    json_object_object_add(message, "role", json_object_new_string("user"));
    json_object_object_add(message, "content", content);
    json_object_array_add(input, message);
    json_object_object_add(root, "input", input);
    json_object_array_add(tools, forget_tool_definition());
    json_object_array_add(tools, clear_tool_definition());
    json_object_array_add(tools, draw_tool_definition());
    json_object_object_add(root, "tools", tools);
    json_object_object_add(root, "tool_choice", json_object_new_string("auto"));
    return root;
}

static cairo_status_t append_png(void *opaque, const unsigned char *contents, unsigned int length) {
    struct buffer *target = opaque;
    size_t needed = target->length + (size_t)length;
    char *next;
    if (needed > MAX_IMAGE) return CAIRO_STATUS_WRITE_ERROR;
    if (needed > target->capacity) {
        size_t capacity = target->capacity ? target->capacity : 4096U;
        while (capacity < needed) capacity *= 2U;
        next = realloc(target->data, capacity);
        if (!next) return CAIRO_STATUS_NO_MEMORY;
        target->data = next;
        target->capacity = capacity;
    }
    memcpy(target->data + target->length, contents, length);
    target->length = needed;
    return CAIRO_STATUS_SUCCESS;
}

static double bounded_coordinate(json_object *point, const char *name) {
    json_object *value = NULL;
    double coordinate;
    if (!point || !json_object_object_get_ex(point, name, &value)) return 0.0;
    coordinate = json_object_get_double(value);
    if (coordinate < 0.0) return 0.0;
    if (coordinate > 1.0) return 1.0;
    return coordinate;
}

static int render_canvas_png(unsigned char **output, size_t *output_length) {
    size_t canvas_length = 0, stroke_index;
    char *canvas_text = read_file(CANVAS_PATH, MAX_MESSAGE, &canvas_length);
    json_object *canvas = NULL, *strokes = NULL, *field = NULL;
    int width = 1404, height = 1100;
    cairo_surface_t *surface = NULL;
    cairo_t *context = NULL;
    struct buffer png = {0};
    int result = -1;
    if (!canvas_text || !canvas_length) goto done;
    canvas = json_tokener_parse(canvas_text);
    if (!canvas || json_object_get_type(canvas) != json_type_object ||
        !json_object_object_get_ex(canvas, "strokes", &strokes) || json_object_get_type(strokes) != json_type_array) goto done;
    if (json_object_object_get_ex(canvas, "surface_width", &field)) width = json_object_get_int(field);
    if (json_object_object_get_ex(canvas, "surface_height", &field)) height = json_object_get_int(field);
    if (width < 320 || width > 2400 || height < 320 || height > 2400 || (long)width * height > 4500000L) goto done;
    surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
    if (cairo_surface_status(surface) != CAIRO_STATUS_SUCCESS) goto done;
    context = cairo_create(surface);
    if (cairo_status(context) != CAIRO_STATUS_SUCCESS) goto done;
    cairo_set_source_rgb(context, 1.0, 1.0, 1.0);
    cairo_paint(context);
    cairo_set_line_cap(context, CAIRO_LINE_CAP_ROUND);
    cairo_set_line_join(context, CAIRO_LINE_JOIN_ROUND);
    for (stroke_index = 0; stroke_index < json_object_array_length(strokes) && stroke_index < 256U; stroke_index++) {
        json_object *stroke = json_object_array_get_idx(strokes, stroke_index), *points = NULL, *tool = NULL;
        size_t point_index, point_count;
        int eraser = 0;
        if (!stroke || !json_object_object_get_ex(stroke, "points", &points) || json_object_get_type(points) != json_type_array) continue;
        if (json_object_object_get_ex(stroke, "tool", &tool) && json_object_get_type(tool) == json_type_string)
            eraser = !strcmp(json_object_get_string(tool), "eraser");
        point_count = json_object_array_length(points);
        if (!point_count) continue;
        cairo_set_source_rgb(context, eraser ? 1.0 : 0.09, eraser ? 1.0 : 0.09, eraser ? 1.0 : 0.075);
        cairo_set_line_width(context, eraser ? 18.0 : 3.2);
        for (point_index = 0; point_index < point_count && point_index < 1000U; point_index++) {
            json_object *point = json_object_array_get_idx(points, point_index);
            double x = bounded_coordinate(point, "x") * width;
            double y = bounded_coordinate(point, "y") * height;
            if (!point_index) cairo_move_to(context, x, y); else cairo_line_to(context, x, y);
        }
        if (point_count == 1U) {
            json_object *point = json_object_array_get_idx(points, 0);
            cairo_new_sub_path(context);
            cairo_arc(context, bounded_coordinate(point, "x") * width, bounded_coordinate(point, "y") * height,
                      eraser ? 9.0 : 1.6, 0.0, 6.283185307179586);
            cairo_fill(context);
        } else {
            cairo_stroke(context);
        }
    }
    cairo_surface_flush(surface);
    if (cairo_surface_write_to_png_stream(surface, append_png, &png) != CAIRO_STATUS_SUCCESS || png.length < 24U) goto done;
    *output = (unsigned char *)png.data;
    *output_length = png.length;
    png.data = NULL;
    result = 0;
done:
    free(png.data);
    if (context) cairo_destroy(context);
    if (surface) cairo_surface_destroy(surface);
    if (canvas) json_object_put(canvas);
    free(canvas_text);
    return result;
}

static int append_text(char **target, size_t *length, const char *text) {
    size_t addition = strlen(text), separator = *length ? 1U : 0U;
    char *next;
    if (*length + separator + addition > 8192U) return -1;
    next = realloc(*target, *length + separator + addition + 1U);
    if (!next) return -1;
    *target = next;
    if (separator) next[(*length)++] = '\n';
    memcpy(next + *length, text, addition + 1U);
    *length += addition;
    return 0;
}

static int valid_vector_drawing(json_object *parsed) {
    json_object *quadrant = NULL, *paths = NULL;
    const char *name;
    size_t path_index;
    if (!parsed || json_object_get_type(parsed) != json_type_object || json_object_object_length(parsed) != 2 ||
        !json_object_object_get_ex(parsed, "quadrant", &quadrant) || json_object_get_type(quadrant) != json_type_string ||
        !json_object_object_get_ex(parsed, "paths", &paths) || json_object_get_type(paths) != json_type_array ||
        json_object_array_length(paths) < 1U || json_object_array_length(paths) > 8U) return 0;
    name = json_object_get_string(quadrant);
    if (strcmp(name, "top_left") && strcmp(name, "top_right") && strcmp(name, "bottom_left") && strcmp(name, "bottom_right")) return 0;
    for (path_index = 0; path_index < json_object_array_length(paths); path_index++) {
        json_object *path = json_object_array_get_idx(paths, path_index);
        size_t point_index;
        if (!path || json_object_get_type(path) != json_type_array || json_object_array_length(path) < 1U || json_object_array_length(path) > 64U) return 0;
        for (point_index = 0; point_index < json_object_array_length(path); point_index++) {
            json_object *point = json_object_array_get_idx(path, point_index), *x = NULL, *y = NULL;
            double x_value, y_value;
            if (!point || json_object_get_type(point) != json_type_object || json_object_object_length(point) != 2 ||
                !json_object_object_get_ex(point, "x", &x) || !json_object_object_get_ex(point, "y", &y) ||
                (json_object_get_type(x) != json_type_int && json_object_get_type(x) != json_type_double) ||
                (json_object_get_type(y) != json_type_int && json_object_get_type(y) != json_type_double)) return 0;
            x_value = json_object_get_double(x); y_value = json_object_get_double(y);
            if (x_value < 0.0 || x_value > 1.0 || y_value < 0.0 || y_value > 1.0) return 0;
        }
    }
    return 1;
}

static int parse_response(const char *contents, char **reply, char **final_line, char **tier, struct model_action *action) {
    json_object *root = json_tokener_parse(contents), *output = NULL, *service = NULL;
    size_t reply_length = 0;
    size_t index;
    int saw_forget_call = 0;
    if (!root || !json_object_object_get_ex(root, "output", &output) || json_object_get_type(output) != json_type_array) goto fail;
    if (json_object_object_get_ex(root, "service_tier", &service) && json_object_get_type(service) == json_type_string)
        *tier = strdup(json_object_get_string(service));
    for (index = 0; index < json_object_array_length(output); index++) {
        json_object *item = json_object_array_get_idx(output, index), *type = NULL;
        const char *type_text;
        if (!item || !json_object_object_get_ex(item, "type", &type)) continue;
        type_text = json_object_get_string(type);
        if (!strcmp(type_text, "function_call")) {
            json_object *name = NULL, *arguments = NULL, *call_id = NULL;
            int handled = 0;
            if (json_object_object_get_ex(item, "name", &name) && !strcmp(json_object_get_string(name), "forget_everything") &&
                json_object_object_get_ex(item, "arguments", &arguments)) {
                handled = 1;
                saw_forget_call = 1;
                json_object *parsed = json_tokener_parse(json_object_get_string(arguments)), *line = NULL;
                if (parsed && json_object_object_get_ex(parsed, "final_line", &line) && json_object_get_type(line) == json_type_string) {
                    const char *value = json_object_get_string(line);
                    size_t length = strlen(value);
                    if (length >= 1 && length <= 1000) *final_line = strdup(value);
                }
                if (parsed) json_object_put(parsed);
            } else if (action && action->type == ACTION_NONE && json_object_object_get_ex(item, "name", &name) &&
                       json_object_object_get_ex(item, "arguments", &arguments) && json_object_object_get_ex(item, "call_id", &call_id) &&
                       json_object_get_type(call_id) == json_type_string && valid_identifier(json_object_get_string(call_id))) {
                const char *tool_name = json_object_get_string(name);
                json_object *parsed = json_tokener_parse(json_object_get_string(arguments));
                if (!strcmp(tool_name, "clear_canvas") && parsed && json_object_get_type(parsed) == json_type_object && !json_object_object_length(parsed)) {
                    handled = 1;
                    action->type = ACTION_CLEAR;
                    action->call_id = strdup(json_object_get_string(call_id));
                } else if (!strcmp(tool_name, "draw_vector") && valid_vector_drawing(parsed)) {
                    handled = 1;
                    action->type = ACTION_DRAW;
                    action->call_id = strdup(json_object_get_string(call_id));
                    action->drawing = strdup(json_object_to_json_string_ext(parsed, JSON_C_TO_STRING_PLAIN));
                }
                if (parsed) json_object_put(parsed);
            }
            if (!handled) goto fail;
        } else if (!strcmp(type_text, "message")) {
            json_object *parts = NULL;
            size_t part_index;
            if (!json_object_object_get_ex(item, "content", &parts) || json_object_get_type(parts) != json_type_array) continue;
            for (part_index = 0; part_index < json_object_array_length(parts); part_index++) {
                json_object *part = json_object_array_get_idx(parts, part_index), *part_type = NULL, *text = NULL;
                if (!part || !json_object_object_get_ex(part, "type", &part_type)) continue;
                if (!strcmp(json_object_get_string(part_type), "output_text") && json_object_object_get_ex(part, "text", &text))
                    (void)append_text(reply, &reply_length, json_object_get_string(text));
                else if (!strcmp(json_object_get_string(part_type), "refusal") && json_object_object_get_ex(part, "refusal", &text))
                    (void)append_text(reply, &reply_length, json_object_get_string(text));
            }
        }
    }
    if (saw_forget_call && (!*final_line || (action && action->type != ACTION_NONE))) goto fail;
    if (action && action->type != ACTION_NONE && (!action->call_id || (action->type == ACTION_DRAW && !action->drawing))) goto fail;
    if (!*reply) *reply = strdup("");
    json_object_put(root);
    return *reply && (!*final_line || **final_line) ? 0 : -1;
fail:
    if (root) json_object_put(root);
    free(*reply);
    free(*final_line);
    free(*tier);
    if (action) { free(action->call_id); free(action->drawing); memset(action, 0, sizeof(*action)); }
    *reply = NULL;
    *final_line = NULL;
    *tier = NULL;
    return -1;
}

static int parse_response_metadata(const char *contents, unsigned long *tokens, unsigned long *compactions) {
    json_object *root = json_tokener_parse(contents), *usage = NULL, *total = NULL, *output = NULL;
    size_t index;
    *tokens = 0;
    *compactions = 0;
    if (!root || json_object_get_type(root) != json_type_object) goto fail;
    if (json_object_object_get_ex(root, "usage", &usage) && json_object_get_type(usage) == json_type_object &&
        json_object_object_get_ex(usage, "total_tokens", &total)) {
        int64_t value = json_object_get_int64(total);
        if (value > 0) *tokens = (unsigned long)value;
    }
    if (json_object_object_get_ex(root, "output", &output) && json_object_get_type(output) == json_type_array) {
        for (index = 0; index < json_object_array_length(output); index++) {
            json_object *item = json_object_array_get_idx(output, index), *type = NULL;
            if (item && json_object_object_get_ex(item, "type", &type) && json_object_get_type(type) == json_type_string &&
                !strcmp(json_object_get_string(type), "compaction")) (*compactions)++;
        }
    }
    json_object_put(root);
    return 0;
fail:
    if (root) json_object_put(root);
    return -1;
}

static json_object *build_tool_output_request(const char *conversation, const char *prompt, const char *safety_id,
                                              const char *call_id, const char *output) {
    json_object *root = json_object_new_object(), *reasoning = json_object_new_object();
    json_object *input = json_object_new_array(), *result = json_object_new_object();
    json_object_object_add(root, "model", json_object_new_string(current_settings.model));
    json_object_object_add(reasoning, "effort", json_object_new_string("low"));
    json_object_object_add(root, "reasoning", reasoning);
    json_object_object_add(root, "service_tier", json_object_new_string(api_service_tier()));
    json_object_object_add(root, "conversation", json_object_new_string(conversation));
    json_object_object_add(root, "instructions", json_object_new_string(prompt));
    json_object_object_add(root, "max_output_tokens", json_object_new_int(320));
    json_object_object_add(root, "safety_identifier", json_object_new_string(safety_id));
    add_context_management(root);
    json_object_object_add(result, "type", json_object_new_string("function_call_output"));
    json_object_object_add(result, "call_id", json_object_new_string(call_id));
    json_object_object_add(result, "output", json_object_new_string(output));
    json_object_array_add(input, result);
    json_object_object_add(root, "input", input);
    return root;
}

static int count_context_tokens(const char *key, const char *conversation, unsigned long *tokens) {
    json_object *request = json_object_new_object(), *root = NULL, *field = NULL;
    struct buffer response = {0};
    long status = 0;
    int result = -1;
    *tokens = 0;
    if (!conversation) { json_object_put(request); return 0; }
    json_object_object_add(request, "model", json_object_new_string(current_settings.model));
    json_object_object_add(request, "conversation", json_object_new_string(conversation));
    if (api_request("/responses/input_tokens", "POST", json_object_to_json_string_ext(request, JSON_C_TO_STRING_PLAIN),
                    key, &response, &status) || status < 200 || status >= 300 || !response.data) goto done;
    root = json_tokener_parse(response.data);
    if (!root || !json_object_object_get_ex(root, "input_tokens", &field)) goto done;
    {
        int64_t value = json_object_get_int64(field);
        if (value < 0) goto done;
        *tokens = (unsigned long)value;
    }
    result = 0;
done:
    json_object_put(request);
    if (root) json_object_put(root);
    free(response.data);
    return result;
}

static int inspect_conversation_items(const char *key, const char *conversation,
                                      unsigned long *turns, unsigned long *compactions) {
    char path[600], after[241] = {0};
    size_t page;
    *turns = 0;
    *compactions = 0;
    if (!conversation) return 0;
    for (page = 0; page < 100U; page++) {
        struct buffer response = {0};
        json_object *root = NULL, *data = NULL, *more = NULL, *last = NULL;
        long status = 0;
        size_t index;
        int has_more, result = -1;
        if (after[0]) snprintf(path, sizeof(path), "/conversations/%s/items?limit=100&order=asc&after=%s", conversation, after);
        else snprintf(path, sizeof(path), "/conversations/%s/items?limit=100&order=asc", conversation);
        if (api_request(path, NULL, NULL, key, &response, &status) || status < 200 || status >= 300 || !response.data) goto page_done;
        root = json_tokener_parse(response.data);
        if (!root || !json_object_object_get_ex(root, "data", &data) || json_object_get_type(data) != json_type_array ||
            !json_object_object_get_ex(root, "has_more", &more)) goto page_done;
        for (index = 0; index < json_object_array_length(data); index++) {
            json_object *item = json_object_array_get_idx(data, index), *type = NULL, *role = NULL;
            if (!item || !json_object_object_get_ex(item, "type", &type) || json_object_get_type(type) != json_type_string) continue;
            if (!strcmp(json_object_get_string(type), "compaction")) (*compactions)++;
            else if (!strcmp(json_object_get_string(type), "message") &&
                     json_object_object_get_ex(item, "role", &role) && json_object_get_type(role) == json_type_string &&
                     !strcmp(json_object_get_string(role), "user")) (*turns)++;
        }
        has_more = json_object_get_boolean(more);
        if (!has_more) result = 0;
        else if (json_object_object_get_ex(root, "last_id", &last) && json_object_get_type(last) == json_type_string &&
                 valid_identifier(json_object_get_string(last))) {
            snprintf(after, sizeof(after), "%s", json_object_get_string(last));
            result = 1;
        }
page_done:
        if (root) json_object_put(root);
        free(response.data);
        if (result <= 0) return result;
    }
    return -1;
}

static int perform_status_refresh(const char *key) {
    struct conversation_stats stats;
    char *conversation = read_identifier_file(CONVERSATION_PATH);
    unsigned long tokens = 0, turns = 0, compactions = 0;
    load_stats(&stats);
    if (count_context_tokens(key, conversation, &tokens) ||
        inspect_conversation_items(key, conversation, &turns, &compactions)) { free(conversation); return -1; }
    stats.context_tokens = tokens > CONTEXT_LIMIT ? CONTEXT_LIMIT : tokens;
    stats.turns = turns;
    stats.compactions = compactions;
    if (save_stats(&stats)) { free(conversation); return -1; }
    send_stats(&stats);
    free(conversation);
    return 0;
}

static json_object *build_compaction_request(const char *conversation) {
    json_object *root = json_object_new_object(), *reasoning = json_object_new_object();
    json_object *input = json_object_new_array(), *trigger = json_object_new_object();
    json_object_object_add(root, "model", json_object_new_string(current_settings.model));
    json_object_object_add(reasoning, "effort", json_object_new_string("low"));
    json_object_object_add(root, "reasoning", reasoning);
    json_object_object_add(root, "service_tier", json_object_new_string(api_service_tier()));
    json_object_object_add(root, "conversation", json_object_new_string(conversation));
    json_object_object_add(trigger, "type", json_object_new_string("compaction_trigger"));
    json_object_array_add(input, trigger);
    json_object_object_add(root, "input", input);
    add_context_management(root);
    return root;
}

static int perform_compaction(const char *key) {
    char *conversation = read_identifier_file(CONVERSATION_PATH), *reply = NULL, *final_line = NULL, *tier = NULL;
    struct conversation_stats stats;
    struct model_action action = {0};
    struct buffer response = {0};
    json_object *request = NULL;
    unsigned long tokens = 0, compactions = 0, exact_tokens = 0;
    long status = 0;
    int result = -1;
    load_stats(&stats);
    if (!conversation) {
        stats.context_tokens = 0;
        if (save_stats(&stats)) goto done;
        send_stats(&stats);
        send_message(MSG_COMPACTED, "nothing to compact");
        result = 0;
        goto done;
    }
    request = build_compaction_request(conversation);
    if (!request || api_request("/responses", "POST", json_object_to_json_string_ext(request, JSON_C_TO_STRING_PLAIN),
                                key, &response, &status) || status < 200 || status >= 300 || !response.data) goto done;
    if (parse_response(response.data, &reply, &final_line, &tier, &action) || final_line || action.type != ACTION_NONE ||
        parse_response_metadata(response.data, &tokens, &compactions) || !compactions) goto done;
    if (count_context_tokens(key, conversation, &exact_tokens)) goto done;
    stats.compactions += compactions;
    stats.context_tokens = exact_tokens > CONTEXT_LIMIT ? CONTEXT_LIMIT : exact_tokens;
    if (tier && *tier) snprintf(stats.service_tier, sizeof(stats.service_tier), "%s", tier);
    if (save_stats(&stats)) goto done;
    if (tier) (void)write_atomic(TIER_PATH, tier, strlen(tier));
    send_stats(&stats);
    send_message(MSG_COMPACTED, "conversation compacted");
    result = 0;
done:
    free(conversation);
    free(reply);
    free(final_line);
    free(tier);
    free(action.call_id);
    free(action.drawing);
    free(response.data);
    if (request) json_object_put(request);
    return result;
}

static int clear_current_conversation(const char *key) {
    char *current = read_identifier_file(CONVERSATION_PATH);
    char *pending = read_identifier_file(PENDING_CONVERSATION_PATH);
    struct conversation_stats stats;
    if ((pending && delete_conversation(key, pending)) ||
        (current && (!pending || strcmp(current, pending)) && delete_conversation(key, current))) {
        free(current); free(pending); return -1;
    }
    unlink(CONVERSATION_PATH);
    unlink(PENDING_CONVERSATION_PATH);
    unlink(PENDING_LINE_PATH);
    unlink(REPLY_PATH);
    unlink(TIER_PATH);
    memset(&stats, 0, sizeof(stats));
    snprintf(stats.service_tier, sizeof(stats.service_tier), "%s", "not yet observed");
    if (save_stats(&stats)) { free(current); free(pending); return -1; }
    send_message(MSG_CONVERSATION_CLEARED, "conversation cleared");
    send_stats(&stats);
    free(current);
    free(pending);
    return 0;
}

static int perform_turn(unsigned long revision, const char *key) {
    char conversation[241];
    size_t image_length = 0, prompt_length = 0;
    unsigned char *image_bytes = NULL;
    char *encoded = NULL, *prompt = NULL, *safety_id = NULL;
    json_object *request = NULL;
    struct buffer response = {0};
    long status = 0;
    char *reply = NULL, *final_line = NULL, *tier = NULL;
    struct model_action action = {0}, followup_action = {0};
    struct conversation_stats stats;
    unsigned long response_tokens = 0, response_compactions = 0;
    unsigned long followup_tokens = 0, followup_compactions = 0;
    int result = -1;
    (void)revision;
    if (render_canvas_png(&image_bytes, &image_length)) goto done;
    prompt = read_file(PROMPT_PATH, MAX_PROMPT, &prompt_length);
    if (!prompt || !prompt_length || load_conversation(key, conversation)) goto done;
    encoded = base64_encode(image_bytes, image_length);
    safety_id = safety_identifier();
    if (!encoded || !safety_id) goto done;
    request = build_response_request(conversation, prompt, encoded, safety_id);
    if (!request) goto done;
    if (api_request("/responses", "POST", json_object_to_json_string_ext(request, JSON_C_TO_STRING_PLAIN), key, &response, &status) || status < 200 || status >= 300 || !response.data) goto done;
    if (parse_response(response.data, &reply, &final_line, &tier, &action) ||
        parse_response_metadata(response.data, &response_tokens, &response_compactions)) goto done;
    if (action.type != ACTION_NONE) {
        struct buffer followup = {0};
        json_object *followup_request;
        long followup_status = 0;
        const char *result_text = action.type == ACTION_CLEAR ? "The canvas was cleared." : "The vector drawing was added to the requested quadrant.";
        free(reply); reply = NULL;
        followup_request = build_tool_output_request(conversation, prompt, safety_id, action.call_id, result_text);
        if (!followup_request || api_request("/responses", "POST", json_object_to_json_string_ext(followup_request, JSON_C_TO_STRING_PLAIN),
                                            key, &followup, &followup_status) || followup_status < 200 || followup_status >= 300 || !followup.data) {
            if (followup_request) json_object_put(followup_request);
            free(followup.data);
            goto done;
        }
        json_object_put(followup_request);
        free(tier); tier = NULL;
        if (parse_response(followup.data, &reply, &final_line, &tier, &followup_action) ||
            followup_action.type != ACTION_NONE || final_line ||
            parse_response_metadata(followup.data, &followup_tokens, &followup_compactions)) {
            free(followup.data);
            goto done;
        }
        free(followup.data);
        if (action.type == ACTION_CLEAR) send_message(MSG_CLEAR_CANVAS, "");
        else send_message(MSG_DRAW_VECTOR, action.drawing);
    }
    if (tier) (void)write_atomic(TIER_PATH, tier, strlen(tier));
    if (final_line) {
        if (write_atomic(PENDING_CONVERSATION_PATH, conversation, strlen(conversation)) ||
            write_atomic(PENDING_LINE_PATH, final_line, strlen(final_line))) goto done;
        if (finish_pending_reset(key) < 1) { send_message(MSG_ERROR, "forgetting is still pending"); goto done; }
        memset(&stats, 0, sizeof(stats));
        snprintf(stats.service_tier, sizeof(stats.service_tier), "%s", "not yet observed");
        if (save_stats(&stats)) goto done;
        send_stats(&stats);
    } else {
        if (!strcmp(reply, "<SILENCE>")) reply[0] = '\0';
        if (write_atomic(REPLY_PATH, reply, strlen(reply))) goto done;
        send_message(MSG_REPLY, reply);
        load_stats(&stats);
        stats.turns++;
        stats.compactions += response_compactions + followup_compactions;
        if (followup_tokens) stats.context_tokens = followup_tokens;
        else if (response_tokens) stats.context_tokens = response_tokens;
        if (stats.context_tokens > CONTEXT_LIMIT) stats.context_tokens = CONTEXT_LIMIT;
        if (tier && *tier) snprintf(stats.service_tier, sizeof(stats.service_tier), "%s", tier);
        if (save_stats(&stats)) goto done;
        send_stats(&stats);
    }
    result = 0;
done:
    if (request) json_object_put(request);
    free(image_bytes);
    free(encoded);
    free(prompt);
    free(safety_id);
    free(response.data);
    free(reply);
    free(final_line);
    free(tier);
    free(action.call_id);
    free(action.drawing);
    free(followup_action.call_id);
    free(followup_action.drawing);
    return result;
}

static void *worker_main(void *opaque) {
    struct worker_input *input = opaque;
    char key[512] = {0};
    struct conversation_stats stats;
    int pending;
    if (read_key(key)) {
        send_message(MSG_ERROR, "OpenAI key is not configured");
        goto done;
    }
    pending = finish_pending_reset(key);
    if (pending < 0) { send_message(MSG_ERROR, "forgetting is still pending"); goto done; }
    if (pending > 0) {
        memset(&stats, 0, sizeof(stats));
        snprintf(stats.service_tier, sizeof(stats.service_tier), "%s", "not yet observed");
        if (save_stats(&stats)) { send_message(MSG_ERROR, "conversation statistics could not be reset"); goto done; }
        send_stats(&stats);
    }
    switch (input->operation) {
    case WORK_TURN:
        if (perform_turn(input->revision, key)) send_message(MSG_ERROR, "Inkling could not answer; change the page to try again");
        break;
    case WORK_STATUS:
        if (perform_status_refresh(key)) send_message(MSG_ERROR, "conversation status could not be refreshed");
        break;
    case WORK_COMPACT:
        if (perform_compaction(key)) send_message(MSG_ERROR, "conversation could not be compacted");
        break;
    case WORK_CLEAR_CONVERSATION:
        if (clear_current_conversation(key)) send_message(MSG_ERROR, "conversation could not be cleared");
        break;
    case WORK_FINISH_RESET:
        break;
    }
done:
    secure_zero(key, sizeof(key));
    pthread_mutex_lock(&worker_lock);
    worker_busy = 0;
    pthread_mutex_unlock(&worker_lock);
    free(input);
    return NULL;
}

static int start_worker(unsigned long revision, enum worker_operation operation) {
    struct worker_input *input;
    pthread_mutex_lock(&worker_lock);
    if (worker_busy) { pthread_mutex_unlock(&worker_lock); return -1; }
    if (worker_started) { pthread_join(worker_thread, NULL); worker_started = 0; }
    input = calloc(1, sizeof(*input));
    if (!input) { pthread_mutex_unlock(&worker_lock); return -1; }
    input->revision = revision;
    input->operation = operation;
    worker_busy = 1;
    if (pthread_create(&worker_thread, NULL, worker_main, input)) { worker_busy = 0; free(input); pthread_mutex_unlock(&worker_lock); return -1; }
    worker_started = 1;
    pthread_mutex_unlock(&worker_lock);
    return 0;
}

static int connect_appload(const char *path) {
    struct sockaddr_un address;
    int descriptor = socket(AF_UNIX, SOCK_SEQPACKET, 0);
    size_t length = strlen(path);
    if (descriptor < 0 || length >= sizeof(address.sun_path)) return -1;
    memset(&address, 0, sizeof(address));
    address.sun_family = AF_UNIX;
    memcpy(address.sun_path, path, length + 1U);
    if (connect(descriptor, (struct sockaddr *)&address, sizeof(address))) { close(descriptor); return -1; }
    return descriptor;
}

static ssize_t receive_packet(void *contents, size_t length) {
    ssize_t received;
    do {
        received = recv(socket_fd, contents, length, 0);
    } while (received < 0 && errno == EINTR && !stopping);
    return received;
}

static int self_test(const char *prompt_path) {
    FILE *prompt = fopen(prompt_path, "r");
    char contents[MAX_PROMPT + 1U];
    char *encoded = NULL, *reply = NULL, *final_line = NULL, *tier = NULL;
    struct model_action action = {0};
    struct app_settings settings = {0};
    json_object *request = NULL, *tool_request = NULL, *compact_request = NULL, *field = NULL, *reasoning = NULL;
    unsigned long tokens = 0, compactions = 0;
    size_t length;
    int result = 1;
    static const char response[] =
        "{\"service_tier\":\"priority\",\"usage\":{\"total_tokens\":321},\"output\":[{\"type\":\"compaction\"},{\"type\":\"message\",\"content\":[{\"type\":\"output_text\",\"text\":\"hmm\"}]}]}";
    static const char reset[] =
        "{\"output\":[{\"type\":\"function_call\",\"name\":\"forget_everything\",\"arguments\":\"{\\\"final_line\\\":\\\"See you anew.\\\"}\"}]}";
    static const char invalid_reset[] =
        "{\"output\":[{\"type\":\"function_call\",\"name\":\"forget_everything\",\"arguments\":\"{}\"}]}";
    static const char clear[] =
        "{\"output\":[{\"type\":\"function_call\",\"call_id\":\"call_clear\",\"name\":\"clear_canvas\",\"arguments\":\"{}\"}]}";
    static const char draw[] =
        "{\"output\":[{\"type\":\"function_call\",\"call_id\":\"call_draw\",\"name\":\"draw_vector\",\"arguments\":\"{\\\"quadrant\\\":\\\"top_left\\\",\\\"paths\\\":[[{\\\"x\\\":0,\\\"y\\\":0},{\\\"x\\\":1,\\\"y\\\":1}]]}\"}]}";
    static const char invalid_draw[] =
        "{\"output\":[{\"type\":\"function_call\",\"call_id\":\"call_draw\",\"name\":\"draw_vector\",\"arguments\":\"{\\\"quadrant\\\":\\\"center\\\",\\\"paths\\\":[]}\"}]}";
    if (!prompt) goto done;
    length = fread(contents, 1, MAX_PROMPT, prompt);
    if (ferror(prompt)) { fclose(prompt); prompt = NULL; goto done; }
    if (fclose(prompt)) { prompt = NULL; goto done; }
    prompt = NULL;
    contents[length] = '\0';
    if (!strstr(contents, "<SILENCE>") || !strstr(contents, "Handwritten text") || !strstr(contents, "forget_everything") || !strstr(contents, "clear_canvas") ||
        !strstr(contents, "draw_vector") || strcmp(DEFAULT_MODEL, "gpt-5.6-luna")) goto done;
    if (parse_settings("{\"model\":\"gpt-5.6-terra\",\"service_tier\":\"normal\"}", &settings) ||
        strcmp(settings.model, "gpt-5.6-terra") || strcmp(settings.service_tier, "normal") ||
        !parse_settings("{\"model\":\"other\",\"service_tier\":\"fast\"}", &settings)) goto done;
    current_settings = settings;
    encoded = base64_encode((const unsigned char *)"Man", 3);
    if (!encoded || strcmp(encoded, "TWFu")) goto done;
    request = build_response_request("conv_example", contents, encoded, "inkling-example");
    if (!request || !json_object_object_get_ex(request, "model", &field) || strcmp(json_object_get_string(field), "gpt-5.6-terra") ||
        !json_object_object_get_ex(request, "service_tier", &field) || strcmp(json_object_get_string(field), "auto") ||
        !json_object_object_get_ex(request, "reasoning", &reasoning) ||
        !json_object_object_get_ex(reasoning, "effort", &field) || strcmp(json_object_get_string(field), "low") ||
        !json_object_object_get_ex(request, "context_management", &field) || json_object_get_type(field) != json_type_array) goto done;
    if (parse_response(response, &reply, &final_line, &tier, &action) || strcmp(reply, "hmm") || final_line ||
        action.type != ACTION_NONE || !tier || strcmp(tier, "priority")) goto done;
    if (parse_response_metadata(response, &tokens, &compactions) || tokens != 321UL || compactions != 1UL) goto done;
    free(reply); reply = NULL; free(tier); tier = NULL;
    if (parse_response(reset, &reply, &final_line, &tier, &action) || !final_line || strcmp(final_line, "See you anew.")) goto done;
    free(reply); reply = NULL; free(final_line); final_line = NULL; free(tier); tier = NULL;
    if (!parse_response(invalid_reset, &reply, &final_line, &tier, &action)) goto done;
    if (parse_response(clear, &reply, &final_line, &tier, &action) || action.type != ACTION_CLEAR || strcmp(action.call_id, "call_clear")) goto done;
    free(reply); reply = NULL; free(action.call_id); action.call_id = NULL; action.type = ACTION_NONE;
    if (parse_response(draw, &reply, &final_line, &tier, &action) || action.type != ACTION_DRAW || !action.drawing) goto done;
    free(reply); reply = NULL; free(action.call_id); action.call_id = NULL; free(action.drawing); action.drawing = NULL; action.type = ACTION_NONE;
    if (!parse_response(invalid_draw, &reply, &final_line, &tier, &action)) goto done;
    tool_request = build_tool_output_request("conv_example", contents, "inkling-example", "call_draw", "The vector drawing was added.");
    if (!tool_request || !json_object_object_get_ex(tool_request, "input", &field) || json_object_get_type(field) != json_type_array ||
        json_object_array_length(field) != 1U) goto done;
    compact_request = build_compaction_request("conv_example");
    if (!compact_request || !json_object_object_get_ex(compact_request, "input", &field) ||
        json_object_get_type(field) != json_type_array || json_object_array_length(field) != 1U ||
        !json_object_object_get_ex(json_object_array_get_idx(field, 0), "type", &reasoning) ||
        strcmp(json_object_get_string(reasoning), "compaction_trigger")) goto done;
    puts("inkling backend self-test: ok");
    result = 0;
done:
    if (prompt) fclose(prompt);
    if (request) json_object_put(request);
    if (tool_request) json_object_put(tool_request);
    if (compact_request) json_object_put(compact_request);
    free(encoded);
    free(reply);
    free(final_line);
    free(tier);
    free(action.call_id);
    free(action.drawing);
    return result;
}

int main(int argc, char **argv) {
    struct header message;
    char *body = NULL;
    if ((argc == 2 || argc == 3) && !strcmp(argv[1], "--self-test")) return self_test(argc == 3 ? argv[2] : PROMPT_PATH);
    if (argc == 2 && !strcmp(argv[1], "--delete-conversation")) return delete_stored_conversations();
    if (argc != 2 || make_directories() || curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK ||
        (socket_fd = connect_appload(argv[1])) < 0) return 1;
    load_settings();
    send_initial_state();
    if (!access(PENDING_CONVERSATION_PATH, F_OK)) (void)start_worker(0, WORK_FINISH_RESET);
    while (!stopping && receive_packet(&message, sizeof(message)) == (ssize_t)sizeof(message) && message.length <= MAX_MESSAGE) {
        free(body);
        body = calloc((size_t)message.length + 1U, 1);
        if (!body || (message.length && receive_packet(body, message.length) != (ssize_t)message.length)) break;
        if (message.type == MSG_SYSTEM_TERMINATE) break;
        if (message.type == MSG_SYSTEM_NEW_COORDINATOR) send_initial_state();
        else if (message.type == MSG_PERSIST) {
            if (save_canvas(body, message.length)) send_message(MSG_ERROR, "page state could not be saved");
        } else if (message.type == MSG_SUBMIT) {
            char *end = NULL;
            unsigned long revision = strtoul(body, &end, 10);
            if (!body[0] || !end || *end || !revision || start_worker(revision, WORK_TURN))
                send_message(MSG_ERROR, "Inkling is already thinking");
        } else if (message.type == MSG_REQUEST_STATUS) {
            if (start_worker(0, WORK_STATUS)) send_message(MSG_ERROR, "Inkling is already thinking");
        } else if (message.type == MSG_REQUEST_COMPACT) {
            if (start_worker(0, WORK_COMPACT)) send_message(MSG_ERROR, "Inkling is already thinking");
        } else if (message.type == MSG_REQUEST_CLEAR_CONVERSATION) {
            if (start_worker(0, WORK_CLEAR_CONVERSATION)) send_message(MSG_ERROR, "Inkling is already thinking");
        } else if (message.type == MSG_REQUEST_PROMPT) {
            size_t prompt_length = 0;
            char *prompt = read_file(PROMPT_PATH, MAX_PROMPT, &prompt_length);
            if (!prompt) send_message(MSG_ERROR, "system prompt could not be loaded");
            else { send_message(MSG_PROMPT, prompt); free(prompt); }
        } else if (message.type == MSG_UPDATE_SETTINGS) {
            struct app_settings requested = {0};
            struct conversation_stats stats;
            int busy_now;
            pthread_mutex_lock(&worker_lock);
            busy_now = worker_busy;
            if (!busy_now && !parse_settings(body, &requested) && !save_settings(&requested)) current_settings = requested;
            else if (!busy_now) busy_now = -1;
            pthread_mutex_unlock(&worker_lock);
            if (busy_now > 0) send_message(MSG_ERROR, "Inkling is already thinking");
            else if (busy_now < 0) send_message(MSG_ERROR, "model setting could not be saved");
            else {
                load_stats(&stats);
                send_stats(&stats);
                send_message(MSG_STATUS, "settings saved");
            }
        }
    }
    stopping = 1;
    shutdown(socket_fd, SHUT_RDWR);
    close(socket_fd);
    if (worker_started) pthread_join(worker_thread, NULL);
    free(body);
    curl_global_cleanup();
    return 0;
}
