static IOSurfaceRef surfaces[4]={NULL,NULL,NULL,NULL};

static unsigned registered=0;

static void sendSurface(
    IOSurfaceRef surface,
    NSString *name
) {

    int index=-1;

    if([name isEqualToString:@"input-rg"]) index=0;
    if([name isEqualToString:@"input-rgba"]) index=1;
    if([name isEqualToString:@"output-rg"]) index=2;
    if([name isEqualToString:@"output-rgba"]) index=3;

    if(index<0 || surfaces[index])
        return;

    surfaces[index]=(IOSurfaceRef)CFRetain(surface);

    registered++;

    fprintf(stderr,
        "N35 REGISTER SLOT: %d id=%u\n",
        index,IOSurfaceGetID(surface));

    fflush(stderr);

    if(registered!=4)
        return;

    const char *r=getenv("N34_MARKERS");
    const char *s=getenv("N34_SERVICE");

    if(!r || !s)
        return;

    NSString *root=@(r);
    NSString *service=@(s);

    dispatch_async(
        dispatch_get_global_queue(
            QOS_CLASS_USER_INITIATED,0),
        ^{
        @autoreleasepool {

            NSString *ready=[root
                stringByAppendingPathComponent:@"ready-batch"];

            NSString *ack=[root
                stringByAppendingPathComponent:@"ack-batch"];

            BOOL completed=NO;

            for(int i=0;i<300;i++) {

                if([[NSFileManager defaultManager]
                    fileExistsAtPath:ready]) {
                    completed=YES;
                    break;
                }

                usleep(10000);
            }

            if(completed) {

                xpc_connection_t connection=
                    xpc_connection_create_mach_service(
                        service.UTF8String,NULL,0);

                if(connection) {

                    xpc_connection_set_event_handler(
                        connection,^(xpc_object_t event){});

                    xpc_connection_resume(connection);

                    xpc_object_t message=
                        xpc_dictionary_create(NULL,NULL,0);

                    xpc_dictionary_set_string(
                        message,"pair",
                        root.lastPathComponent.UTF8String);

                    BOOL payloadOK=YES;

                    for(int i=0;i<4;i++) {

                        char key[32],idkey[32];

                        snprintf(key,sizeof(key),"surface%d",i);
                        snprintf(idkey,sizeof(idkey),"id%d",i);

                        xpc_object_t payload=
                            IOSurfaceCreateXPCObject(surfaces[i]);

                        if(!payload) {
                            payloadOK=NO;
                            break;
                        }

                        xpc_dictionary_set_value(
                            message,key,payload);

                        xpc_dictionary_set_uint64(
                            message,idkey,
                            IOSurfaceGetID(surfaces[i]));

                        xpc_release(payload);
                    }

                    if(payloadOK) {

                        xpc_object_t reply=
                            xpc_connection_send_message_with_reply_sync(
                                connection,message);

                        BOOL ok=reply &&
                            xpc_get_type(reply)==XPC_TYPE_DICTIONARY &&
                            xpc_dictionary_get_bool(reply,"ok");

                        if(ok &&
                            [[NSData data] writeToFile:ack atomically:YES]) {

                            fprintf(stderr,
                                "N35 SHADER BATCH ACK: %s\n",
                                root.lastPathComponent.UTF8String);
                        }

                        if(reply)
                            xpc_release(reply);
                    }

                    xpc_release(message);

                    xpc_connection_cancel(connection);
                    xpc_release(connection);
                }
            }

            for(int i=0;i<4;i++) {

                CFRelease(surfaces[i]);
                surfaces[i]=NULL;
            }

            fflush(stderr);
        }
    });
}
