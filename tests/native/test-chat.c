#define CHAT_DIAGNOSTIC
#define main chat_backend_main
#include "../../src/chat/backend/chat-backend.c"
#undef main
#include <assert.h>

int main(void) {
    char id[65];
    assert(!action_id("{\"id\":\"test-123\",\"kind\":\"send\"}",id));
    assert(!strcmp(id,"test-123"));
    assert(action_id("{\"id\":\"../escape\"}",id));
    struct outbox_entry a={.name="z.json",.time={1,0}},b={.name="a.json",.time={2,0}};
    assert(oldest_first(&a,&b)<0);
    b.time.tv_sec=1;b.time.tv_nsec=1;assert(oldest_first(&a,&b)<0);
    atomic_store(&selection_generation,3);
    struct request_context stale={2},current={3},action={-1};
    assert(request_progress(&stale,0,0,0,0));
    assert(!request_progress(&current,0,0,0,0));
    assert(!request_progress(&action,0,0,0,0));
    atomic_store(&stopping,1);assert(request_progress(&action,0,0,0,0));
    atomic_store(&stopping,0);
    load_drafts();
    save_draft("{\"session_key\":\"test-one\",\"draft\":{\"text\":\"A\",\"cursor\":1,\"revision\":123}}");
    save_draft("{\"session_key\":\"test-two\",\"draft\":{\"text\":\"B\",\"cursor\":1,\"revision\":124}}");
    assert(json_object_object_length(drafts)==2);
    save_draft("{\"session_key\":\"test-one\",\"draft\":{\"text\":\"invalid\",\"cursor\":1,\"revision\":\"wrong\"}}");
    json_object *first=json_object_object_get(drafts,"test-one");
    assert(!strcmp(json_object_get_string(json_object_object_get(first,"text")),"A"));
    assert(diagnostic); /* This executable never reads a real config/outbox or writes drafts. */
    json_object_put(drafts);
    puts("Native Chat validation, FIFO ordering, draft isolation, and obsolete-poll cancellation passed.");
    return 0;
}
