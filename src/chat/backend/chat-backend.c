#define _POSIX_C_SOURCE 200809L
#include <curl/curl.h>
#include <json-c/json.h>
#include <stdatomic.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#define CONFIG_PATH "/home/root/.config/paperboard/config"
#define OUTBOX_PATH "/home/root/.local/share/chat/outbox"
#define MAX_CONFIG 16384U
#define MAX_JSON (8U * 1024U * 1024U)
#define MSG_SELECT 1U
#define MSG_ACTION 2U
#define MSG_LOAD_DRAFTS 3U
#define MSG_SAVE_DRAFT 4U
#define MSG_DRAFTS 104U
#define DRAFTS_PATH "/home/root/.local/share/chat/drafts.json"
#define MSG_SNAPSHOT 101U
#define MSG_STATUS 102U
#define MSG_ERROR 103U
#define MSG_REJECTED 105U
#define MSG_SYSTEM_TERMINATE UINT32_MAX
#define MSG_SYSTEM_NEW_COORDINATOR (UINT32_MAX - 1U)

struct header { uint32_t type; uint32_t length; };
struct buffer { char *data; size_t length; size_t capacity; };
struct config { char relay[4096]; char device[80]; char token[512]; char proxy[256]; };
static struct config config;
static int socket_fd = -1;
static atomic_int stopping = 0;
static atomic_int refresh = 1;
static atomic_int selection_generation = 0;
static pthread_mutex_t work_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t work_ready = PTHREAD_COND_INITIALIZER;
static json_object *drafts = NULL;
#ifdef CHAT_DIAGNOSTIC
static int diagnostic = 1;
#else
static int diagnostic = 0;
#endif
static long long cursor = 0;
static char selected[241] = "";
static pthread_mutex_t state_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t send_lock = PTHREAD_MUTEX_INITIALIZER;

static int action_id(const char *body, char id[65]) {
    const char *key = strstr(body, "\"id\":\""); size_t length = 0;
    if (!key) return -1;
    key += 6;
    while (key[length] && key[length] != '"' && length < 64) {
        char value = key[length];
        if (!((value >= 'a' && value <= 'z') || (value >= 'A' && value <= 'Z') ||
              (value >= '0' && value <= '9') || value == '-')) return -1;
        length++;
    }
    if (!length || key[length] != '"') return -1;
    memcpy(id, key, length); id[length] = '\0'; return 0;
}

static int persist_action(const char *body, char path[512]) {
    char id[65], temporary[544]; int fd; size_t length = strlen(body), written = 0;
    if (action_id(body, id) || (mkdir(OUTBOX_PATH, 0700) && errno != EEXIST)) return -1;
    snprintf(path, 512, "%s/%s.json", OUTBOX_PATH, id);
    snprintf(temporary, sizeof(temporary), "%s.tmp.%ld", path, (long)getpid());
    fd = open(temporary, O_WRONLY | O_CREAT | O_EXCL, 0600); if (fd < 0) return -1;
    while (written < length) { ssize_t count = write(fd, body + written, length - written); if (count <= 0) { close(fd); unlink(temporary); return -1; } written += (size_t)count; }
    if (fsync(fd)) { close(fd); unlink(temporary); return -1; }
    if (close(fd) || rename(temporary, path)) { unlink(temporary); return -1; }
    return 0;
}

static void send_message(uint32_t type, const char *text) {
    struct header value = { type, text == NULL ? 0U : (uint32_t)strlen(text) };
    pthread_mutex_lock(&send_lock);
    if (socket_fd >= 0 && send(socket_fd, &value, sizeof(value), MSG_NOSIGNAL) == (ssize_t)sizeof(value) && value.length)
        (void)send(socket_fd, text, value.length, MSG_NOSIGNAL);
    pthread_mutex_unlock(&send_lock);
}

static size_t append(void *contents, size_t size, size_t count, void *user) {
    struct buffer *target = user; size_t bytes = size * count, needed; char *next;
    if (count && bytes / count != size) return 0;
    needed = target->length + bytes + 1; if (needed > MAX_JSON) return 0;
    if (needed > target->capacity) { size_t capacity = target->capacity ? target->capacity : 4096; while (capacity < needed) capacity *= 2; next = realloc(target->data, capacity); if (!next) return 0; target->data = next; target->capacity = capacity; }
    memcpy(target->data + target->length, contents, bytes); target->length += bytes; target->data[target->length] = '\0'; return bytes;
}

static int read_config(void) {
    struct stat metadata; FILE *file; char text[MAX_CONFIG + 1], *line, *save = NULL; size_t count;
    if (lstat(CONFIG_PATH, &metadata) || !S_ISREG(metadata.st_mode) || metadata.st_uid != 0 || (metadata.st_mode & 077)) return -1;
    file = fopen(CONFIG_PATH, "r"); if (!file) return -1; count = fread(text, 1, MAX_CONFIG, file); fclose(file); text[count] = '\0';
    memset(&config, 0, sizeof(config));
    for (line = strtok_r(text, "\n", &save); line; line = strtok_r(NULL, "\n", &save)) {
        char *equals = strchr(line, '='); if (!equals || *line == '#') continue; *equals++ = '\0';
        if (!strcmp(line, "relay_url")) snprintf(config.relay, sizeof(config.relay), "%s", equals);
        else if (!strcmp(line, "device_id")) snprintf(config.device, sizeof(config.device), "%s", equals);
        else if (!strcmp(line, "device_token")) snprintf(config.token, sizeof(config.token), "%s", equals);
        else if (!strcmp(line, "proxy")) snprintf(config.proxy, sizeof(config.proxy), "%s", equals);
    }
    while (strlen(config.relay) && config.relay[strlen(config.relay)-1] == '/') config.relay[strlen(config.relay)-1] = '\0';
    return strncmp(config.relay, "https://", 8) || !config.device[0] || strlen(config.token) < 32 ? -1 : 0;
}

struct request_context { int generation; };
static int request_progress(void *user, curl_off_t total, curl_off_t now, curl_off_t up_total, curl_off_t up_now) {
    const struct request_context *context = user;
    (void)total; (void)now; (void)up_total; (void)up_now;
    return atomic_load(&stopping) || (context->generation >= 0 && context->generation != atomic_load(&selection_generation));
}
static int request(const char *url, const char *method, const char *body, struct buffer *response, long timeout, int generation) {
    struct request_context context = { generation };
    CURL *curl = curl_easy_init(); struct curl_slist *headers = NULL; char authorization[560]; CURLcode result; long status = 0;
    if (!curl) return -1;
    snprintf(authorization, sizeof(authorization), "Authorization: Bearer %s", config.token);
    headers = curl_slist_append(headers, authorization); headers = curl_slist_append(headers, "Content-Type: application/json");
    curl_easy_setopt(curl, CURLOPT_URL, url); curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers); curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, append); curl_easy_setopt(curl, CURLOPT_WRITEDATA, response);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, timeout); curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, 8L); curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 0L); curl_easy_setopt(curl, CURLOPT_PROTOCOLS_STR, "https");
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(curl, CURLOPT_NOPROGRESS, 0L);
    curl_easy_setopt(curl, CURLOPT_XFERINFOFUNCTION, request_progress);
    curl_easy_setopt(curl, CURLOPT_XFERINFODATA, &context);
    if (config.proxy[0]) curl_easy_setopt(curl, CURLOPT_PROXY, config.proxy);
    if (method) { curl_easy_setopt(curl, CURLOPT_CUSTOMREQUEST, method); curl_easy_setopt(curl, CURLOPT_POSTFIELDS, body ? body : "{}"); }
    result = curl_easy_perform(curl); if (result == CURLE_OK) curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
    curl_slist_free_all(headers); curl_easy_cleanup(curl); return result == CURLE_OK && status >= 200 && status < 300 ? 0 : -1;
}

static int deliver_action(const char *body) {
    char url[4600]; struct buffer response = {0}; int result;
    snprintf(url, sizeof(url), "%s/v2/device/%s/chat/actions", config.relay, config.device);
    result = request(url, "POST", body, &response, 15L, -1); free(response.data); return result;
}

struct outbox_entry { char name[80]; struct timespec time; };
static int oldest_first(const void *left, const void *right) {
    const struct outbox_entry *a=left,*b=right;
    if(a->time.tv_sec!=b->time.tv_sec)return a->time.tv_sec<b->time.tv_sec?-1:1;
    if(a->time.tv_nsec!=b->time.tv_nsec)return a->time.tv_nsec<b->time.tv_nsec?-1:1;
    return strcmp(a->name,b->name);
}
static void retry_outbox(void) {
    DIR *directory=opendir(OUTBOX_PATH); struct dirent *entry;
    struct outbox_entry *entries=NULL; size_t count=0;
    if(!directory)return;
    while((entry=readdir(directory))) {
        size_t n=strlen(entry->d_name); char path[512]; struct stat metadata;
        if(n<6||n>=80||strcmp(entry->d_name+n-5,".json"))continue;
        snprintf(path,sizeof(path),"%s/%s",OUTBOX_PATH,entry->d_name);
        if(lstat(path,&metadata)||!S_ISREG(metadata.st_mode)||metadata.st_size>MAX_JSON)continue;
        struct outbox_entry *next=realloc(entries,(count+1)*sizeof(*entries));
        if(!next)break;
        entries=next;
        snprintf(entries[count].name,sizeof(entries[count].name),"%.*s",79,entry->d_name);
        entries[count++].time=metadata.st_mtim;
    }
    closedir(directory);
    if(count>1)qsort(entries,count,sizeof(*entries),oldest_first);
    for(size_t i=0;i<count&&!atomic_load(&stopping);i++) {
        char path[512]; snprintf(path,sizeof(path),"%s/%s",OUTBOX_PATH,entries[i].name);
        FILE *file=fopen(path,"r");if(!file)continue;
        char *body=malloc(MAX_JSON+1);if(!body){fclose(file);break;}
        size_t length=fread(body,1,MAX_JSON,file);int failed=ferror(file);fclose(file);body[length]='\0';
        int delivered=!failed&&length&&!deliver_action(body);
        free(body);
        if(!delivered)break;
        unlink(path);atomic_store(&refresh,1);atomic_fetch_add(&selection_generation,1);
    }
    free(entries);
}
static void *action_loop(void *unused) {
    (void)unused;
    while(!atomic_load(&stopping)) {
        retry_outbox();
        struct timespec until;clock_gettime(CLOCK_REALTIME,&until);until.tv_sec+=2;
        pthread_mutex_lock(&work_lock);
        if(!atomic_load(&stopping))pthread_cond_timedwait(&work_ready,&work_lock,&until);
        pthread_mutex_unlock(&work_lock);
    }
    return NULL;
}
static int write_drafts(void) {
    if(diagnostic)return 0;
    char path[512];snprintf(path,sizeof(path),"%s.tmp.%ld",DRAFTS_PATH,(long)getpid());
    int fd=open(path,O_WRONLY|O_CREAT|O_TRUNC|O_NOFOLLOW,0600);if(fd<0)return -1;
    const char *body=json_object_to_json_string_ext(drafts,JSON_C_TO_STRING_PLAIN);
    size_t size=strlen(body),offset=0;
    while(offset<size){ssize_t n=write(fd,body+offset,size-offset);if(n<=0){close(fd);unlink(path);return -1;}offset+=(size_t)n;}
    int result=fsync(fd);if(close(fd))result=-1;
    if(!result)result=rename(path,DRAFTS_PATH);
    if(result)unlink(path);
    return result;
}
static void load_drafts(void) {
    if(diagnostic){drafts=json_object_new_object();return;}
    struct stat info;
    if(!lstat(DRAFTS_PATH,&info)&&S_ISREG(info.st_mode)&&info.st_uid==0&&!(info.st_mode&077)&&info.st_size<MAX_JSON)
        drafts=json_object_from_file(DRAFTS_PATH);
    if(!drafts||!json_object_is_type(drafts,json_type_object)){
        if(drafts)json_object_put(drafts);
        drafts=json_object_new_object();
    }
}
static void send_drafts(void) {send_message(MSG_DRAFTS,json_object_to_json_string_ext(drafts,JSON_C_TO_STRING_PLAIN));}
static void save_draft(const char *body) {
    json_object *input=json_tokener_parse(body),*session=NULL,*draft=NULL,*text=NULL,*cursor=NULL,*revision=NULL;
    if(!input||!json_object_object_get_ex(input,"session_key",&session)||!json_object_is_type(session,json_type_string)||
       !json_object_object_get_ex(input,"draft",&draft)||!json_object_is_type(draft,json_type_object)||
       !json_object_object_get_ex(draft,"text",&text)||!json_object_is_type(text,json_type_string)||
       !json_object_object_get_ex(draft,"cursor",&cursor)||!json_object_is_type(cursor,json_type_int)||
       !json_object_object_get_ex(draft,"revision",&revision)||!json_object_is_type(revision,json_type_int))goto invalid;
    const char *key=json_object_get_string(session);
    if(strlen(key)<8||strlen(key)>240||json_object_get_string_len(text)>65536||
       json_object_get_int64(cursor)<0||json_object_get_int64(cursor)>16384||
       json_object_get_int64(revision)<0)goto invalid;
    json_object *clean=json_object_new_object();
    json_object_object_add(clean,"text",json_object_get(text));
    json_object_object_add(clean,"cursor",json_object_get(cursor));
    json_object_object_add(clean,"revision",json_object_get(revision));
    json_object_object_add(drafts,key,clean);
    if(write_drafts())send_message(MSG_ERROR,"Could not save the draft; keep Chat open and retry.");
    json_object_put(input);return;
invalid:
    if(input)json_object_put(input);
    send_message(MSG_ERROR,"Invalid draft update.");
}
static void *poll_loop(void *unused) {
    (void)unused;
    while (!stopping) {
        int generation=atomic_load(&selection_generation);
        char url[4700], selection[241]; struct buffer response = {0}; CURL *escape_handle; char *escaped = NULL; long long local_cursor;
        pthread_mutex_lock(&state_lock); snprintf(selection, sizeof(selection), "%s", selected); local_cursor = refresh ? 0 : cursor; refresh = 0; pthread_mutex_unlock(&state_lock);
        escape_handle = curl_easy_init(); if (escape_handle && selection[0]) escaped = curl_easy_escape(escape_handle, selection, 0);
        snprintf(url, sizeof(url), "%s/v2/device/%s/chat/poll?cursor=%lld&wait=25%s%s", config.relay, config.device, local_cursor, escaped ? "&session=" : "", escaped ? escaped : "");
        if (escaped) curl_free(escaped);
        if (escape_handle) curl_easy_cleanup(escape_handle);
        if (request(url, NULL, NULL, &response, 35L, generation) == 0 && response.data && generation == atomic_load(&selection_generation)) {
            const char *found = strstr(response.data, "\"cursor\":"); if (found) cursor = strtoll(found + 9, NULL, 10);
            send_message(MSG_SNAPSHOT, response.data); send_message(MSG_STATUS, "CONNECTED");
        } else if(generation==atomic_load(&selection_generation)&&!atomic_load(&stopping)) { send_message(MSG_ERROR, "Chat relay unavailable; cached conversation retained."); struct timespec delay = {1,0}; nanosleep(&delay, NULL); }
        free(response.data);
    }
    return NULL;
}

static void post_action(const char *body) {
    char path[512];
    if (persist_action(body, path)) {
        char id[65];
        if (!action_id(body,id)) send_message(MSG_REJECTED,id);
        send_message(MSG_ERROR, "Could not persist this action; it remains in the editor. Retry when storage is available.");
        return;
    }
    send_message(MSG_STATUS,"QUEUED");
    pthread_mutex_lock(&work_lock);pthread_cond_signal(&work_ready);pthread_mutex_unlock(&work_lock);
}

static int connect_appload(const char *path) {
    struct sockaddr_un address; int fd = socket(AF_UNIX, SOCK_SEQPACKET, 0); size_t length = strlen(path); if (fd < 0 || length >= sizeof(address.sun_path)) return -1;
    memset(&address, 0, sizeof(address)); address.sun_family = AF_UNIX; memcpy(address.sun_path, path, length + 1);
    if (connect(fd, (struct sockaddr *)&address, sizeof(address))) { close(fd); return -1; } return fd;
}

static void diagnostic_snapshot(void) {
    json_object *snapshot=json_tokener_parse("{\"agents\":[{\"id\":\"diagnostic\",\"name\":\"Offline test\"}],\"sessions\":[{\"session_key\":\"paperchat:diagnostic\",\"title\":\"Offline input test\",\"agent_id\":\"diagnostic\",\"channel\":\"paperchat\",\"message_count\":1,\"run_status\":\"idle\"}],\"messages\":[{\"id\":\"example\",\"role\":\"assistant\",\"body\":\"This is an isolated keyboard and editor test. No private conversations, credentials, outbox entries, or network requests are used.\",\"status\":\"complete\"}],\"actions\":[]}");
    json_object_object_add(snapshot,"selected_session_key",json_object_new_string(selected));
    send_message(MSG_SNAPSHOT,json_object_to_json_string_ext(snapshot,JSON_C_TO_STRING_PLAIN));
    send_message(MSG_STATUS,"OFFLINE DIAGNOSTIC");
    json_object_put(snapshot);
}

int main(int argc, char **argv) {
    pthread_t thread,worker; struct header header; char *body = NULL; int started = 0,worker_started=0;
    if (argc != 2 || curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK || (!diagnostic&&read_config()) || (socket_fd = connect_appload(argv[1])) < 0) return 1;
    if(!diagnostic&&mkdir("/home/root/.local/share/chat",0700)&&errno!=EEXIST)return 1;
    load_drafts();
    if (!diagnostic&&pthread_create(&thread, NULL, poll_loop, NULL) == 0) started = 1;
    if (!diagnostic&&pthread_create(&worker,NULL,action_loop,NULL)==0)worker_started=1;
    if(diagnostic)diagnostic_snapshot();
    while (recv(socket_fd, &header, sizeof(header), 0) == (ssize_t)sizeof(header) && header.length <= MAX_JSON) {
        free(body); body = calloc(header.length + 1U, 1); if (!body || (header.length && recv(socket_fd, body, header.length, 0) != (ssize_t)header.length)) break;
        if (header.type == MSG_SYSTEM_TERMINATE) break;
        if (header.type == MSG_SYSTEM_NEW_COORDINATOR) { pthread_mutex_lock(&state_lock); refresh = 1; pthread_mutex_unlock(&state_lock); send_drafts();if(diagnostic)diagnostic_snapshot(); }
        else if(header.type==MSG_LOAD_DRAFTS)send_drafts();
        else if(header.type==MSG_SAVE_DRAFT)save_draft(body);
        else if (header.type == MSG_SELECT) {
            pthread_mutex_lock(&state_lock);
            snprintf(selected, sizeof(selected), "%s", !strcmp(body, "__list__") ? "" : body);
            refresh = 1;atomic_fetch_add(&selection_generation,1);
            pthread_mutex_unlock(&state_lock);
            if(diagnostic)diagnostic_snapshot();
        }
        else if (header.type == MSG_ACTION) {
            if(diagnostic)send_message(MSG_STATUS,"OFFLINE DIAGNOSTIC · action not sent");
            else post_action(body);
        }
    }
    stopping=1;
    pthread_mutex_lock(&work_lock);pthread_cond_broadcast(&work_ready);pthread_mutex_unlock(&work_lock);
    if(started)pthread_join(thread,NULL);
    if(worker_started)pthread_join(worker,NULL);
    shutdown(socket_fd,SHUT_RDWR);close(socket_fd);
    json_object_put(drafts);free(body);curl_global_cleanup();return 0;
}
