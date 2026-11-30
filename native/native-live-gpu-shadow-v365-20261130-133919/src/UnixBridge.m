#import "Adapter.m"

typedef struct {

    const char *library;
    const char *record;
    const char *service;

    uint64_t result;

} BridgeArgs;

_Static_assert(sizeof(BridgeArgs)==32,"Bridge ABI");

static int32_t route(void *raw) {

    @autoreleasepool {

        BridgeArgs *a=raw;

        if(!a || !a->record || !a->service)
            return (int32_t)0xc000000d;

        a->result=0;

        const char *r=a->record;

        if(strlen(r)>1024)
            return (int32_t)0xc000000d;

        unsigned job=0,slot=0;

        BOOL ok=NO;

        if(sscanf(r,"begin:%u:%u",&job,&slot)==2 &&
           job>=1 && job<=4 && slot<4) {

            static dispatch_once_t once;

            dispatch_once(&once,^{
                installAdapter();
            });

            if(original && !tagJob) {

                tagJob=job;
                tagSlot=slot;
                tagMade=NO;

                ok=YES;
            }

        } else if(strcmp(r,"end")==0) {

            ok=tagJob && tagMade;

            tagJob=0;
            tagSlot=0;
            tagMade=NO;

        } else if(sscanf(r,"abort:%u",&job)==1 &&
                  job>=1 && job<=4) {

            releaseBatch(takeBatch(job));

            ok=YES;

        } else if(strncmp(r,"run:",4)==0) {

            const char *hex=strchr(r+4,':');

            if(!hex ||
               sscanf(r,"run:%u:",&job)!=1 ||
               job<1 || job>4)
                return (int32_t)0xc000000d;

            hex++;

            size_t len=strlen(hex);

            if(len<40 || len>512 ||
               len%8!=0 ||
               strspn(hex,"0123456789abcdef")!=len)
                return (int32_t)0xc000000d;

            NativeBatch batch=takeBatch(job);

            BOOL complete=YES;

            for(int i=0;i<4;i++)
                if(!batch.surfaces[i])
                    complete=NO;

            if(!complete) {

                releaseBatch(batch);

                return (int32_t)0xc0000001;
            }

            char *user=strdup(hex);
            char *service=strdup(a->service);

            if(!user || !service) {

                free(user);
                free(service);

                releaseBatch(batch);

                return (int32_t)0xc0000017;
            }

            dispatch_async(
                dispatch_get_global_queue(
                    QOS_CLASS_USER_INITIATED,0),
                ^{

                @autoreleasepool {

                    xpc_connection_t connection=
                        xpc_connection_create_mach_service(
                            service,NULL,0);

                    BOOL passed=NO;

                    if(connection) {

                        xpc_connection_set_event_handler(
                            connection,
                            ^(xpc_object_t event){});

                        xpc_connection_resume(connection);

                        xpc_object_t message=
                            xpc_dictionary_create(NULL,NULL,0);

                        xpc_dictionary_set_uint64(
                            message,"job",job);

                        xpc_dictionary_set_string(
                            message,"userdata",user);

                        BOOL valid=YES;

                        for(int i=0;i<4;i++) {

                            char key[32],idkey[32];

                            snprintf(key,sizeof(key),
                                     "surface%d",i);

                            snprintf(idkey,sizeof(idkey),
                                     "id%d",i);

                            xpc_object_t payload=
                                IOSurfaceCreateXPCObject(
                                    batch.surfaces[i]);

                            if(!payload) {

                                valid=NO;
                                break;
                            }

                            xpc_dictionary_set_value(
                                message,key,payload);

                            xpc_dictionary_set_uint64(
                                message,idkey,
                                IOSurfaceGetID(
                                    batch.surfaces[i]));

                            xpc_release(payload);
                        }

                        if(valid) {

                            xpc_object_t reply=
                                xpc_connection_send_message_with_reply_sync(
                                    connection,message);

                            passed=reply &&
                                xpc_get_type(reply)==XPC_TYPE_DICTIONARY &&
                                xpc_dictionary_get_bool(reply,"ok");

                            if(reply)
                                xpc_release(reply);
                        }

                        xpc_release(message);

                        xpc_connection_cancel(connection);
                        xpc_release(connection);
                    }

                    fprintf(stderr,
                        "N365 NATIVE SHADOW ACK job=%u %s\n",
                        job,passed?"PASS":"FAIL");

                    fflush(stderr);

                    releaseBatch(batch);

                    free(user);
                    free(service);
                }
            });

            ok=YES;
        }

        if(!ok)
            return (int32_t)0xc0000001;

        a->result=UINT64_C(0x334d4554414c);

        return 0;
    }
}

typedef int32_t (*UnixEntry)(void *);

__attribute__((visibility("default")))
const UnixEntry __wine_unix_call_funcs[]={
    route
};
