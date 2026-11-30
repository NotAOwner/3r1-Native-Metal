#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dispatch/dispatch.h>
#include <xpc/xpc.h>

typedef struct {
    const char *library;
    const char *record;
    const char *service;
    uint64_t result;
} BridgeArgs;

_Static_assert(sizeof(BridgeArgs)==32,"ABI");

static int32_t route(void *raw) {

    BridgeArgs *a=raw;

    if(!a || !a->record || !a->service)
        return (int32_t)0xc000000d;

    a->result=0;

    if(strlen(a->record)>32768 ||
       strlen(a->service)>256)
        return (int32_t)0xc000000d;

    char *record=strdup(a->record);
    char *service=strdup(a->service);

    if(!record || !service) {

        free(record);
        free(service);

        return (int32_t)0xc0000017;
    }

    dispatch_async(
        dispatch_get_global_queue(
            QOS_CLASS_UTILITY,0),
        ^{

        xpc_connection_t connection=
            xpc_connection_create_mach_service(
                service,NULL,0);

        if(connection) {

            xpc_connection_set_event_handler(
                connection,^(xpc_object_t event){});

            xpc_connection_resume(connection);

            xpc_object_t message=
                xpc_dictionary_create(NULL,NULL,0);

            xpc_dictionary_set_string(
                message,"record",record);

            xpc_object_t reply=
                xpc_connection_send_message_with_reply_sync(
                    connection,message);

            int ok=reply &&
                xpc_get_type(reply)==XPC_TYPE_DICTIONARY &&
                xpc_dictionary_get_bool(reply,"ok");

            fprintf(stderr,
                "N36 ARM64 ROUTER ACK: %s\n",
                ok?"PASS":"REJECTED");

            fflush(stderr);

            if(reply)
                xpc_release(reply);

            xpc_release(message);

            xpc_connection_cancel(connection);
            xpc_release(connection);
        }

        free(record);
        free(service);
    });

    a->result=UINT64_C(0x334d4554414c);

    return 0;
}

typedef int32_t (*UnixEntry)(void *);

__attribute__((visibility("default")))
const UnixEntry __wine_unix_call_funcs[]={
    route
};
