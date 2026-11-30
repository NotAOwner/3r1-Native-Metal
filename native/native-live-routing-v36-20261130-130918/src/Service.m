#import "NativeEngine.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <xpc/xpc.h>
#include <unistd.h>
#include <stdio.h>

static N31Engine *engine;

static BOOL validate(NSString *record) {

    NSArray<NSString *> *required=@[
        @"shader=811d22a5c9d794db",
        @"groups=256,1,1",
        @"811d22a5c9d794db Srv s0+0: 256x256 f34",
        @"811d22a5c9d794db Srv s0+8: 256x256 f10",
        @"811d22a5c9d794db Uav s0+16: uav texture 256x256 f34",
        @"811d22a5c9d794db Uav s0+24: uav texture 256x256 f10"
    ];

    for(NSString *part in required) {

        if(![record containsString:part]) {

            printf("N36 CONTRACT REJECTED: missing=%s\n",
                   part.UTF8String);

            return NO;
        }
    }

    if(![engine pipeline:2])
        return NO;

    printf("N36 LIVE CONTRACT ACCEPTED\n");
    printf("N36 LIVE RECORD: %s\n",record.UTF8String);
    printf("N36 NATIVE PIPELINE READY: 811d22a5c9d794db\n");

    fflush(stdout);

    return YES;
}

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=3)
            return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        engine=[[N31Engine alloc] init];

        if(!engine)
            return 2;

        NSError *error=nil;

        NSURL *url=[NSURL fileURLWithPath:@(argv[2])];

        id<MTLLibrary> lib=
            [engine.device newLibraryWithURL:url
                                       error:&error];

        if(!lib) {
            NSLog(@"%@",error);
            return 3;
        }

        id<MTLFunction> fn=
            [lib newFunctionWithName:@"main"];

        if(!fn)
            return 4;

        id<MTLComputePipelineState> p=
            [engine.device
                newComputePipelineStateWithFunction:fn
                                               error:&error];

        if(!p ||
            ![engine registerPipeline:p identifier:2]) {

            NSLog(@"%@",error);
            return 5;
        }

        xpc_connection_t listener=
            xpc_connection_create_mach_service(
                argv[1],
                dispatch_get_main_queue(),
                XPC_CONNECTION_MACH_SERVICE_LISTENER);

        if(!listener)
            return 6;

        xpc_connection_set_event_handler(
            listener,^(xpc_object_t peer) {

            if(xpc_get_type(peer)!=XPC_TYPE_CONNECTION)
                return;

            xpc_connection_set_event_handler(
                peer,^(xpc_object_t message) {

                @autoreleasepool {

                    if(xpc_get_type(message)!=XPC_TYPE_DICTIONARY)
                        return;

                    xpc_object_t reply=
                        xpc_dictionary_create_reply(message);

                    if(!reply)
                        return;

                    BOOL ok=NO;

                    if(xpc_connection_get_euid(peer)==getuid()) {

                        const char *record=
                            xpc_dictionary_get_string(
                                message,"record");

                        if(record)
                            ok=validate(@(record));
                    }

                    xpc_dictionary_set_bool(reply,"ok",ok);

                    xpc_connection_send_message(peer,reply);
                }
            });

            xpc_connection_resume(peer);
        });

        xpc_connection_resume(listener);

        printf("N36 ARM64 LIVE ENGINE READY: %s\n",
               engine.device.name.UTF8String);

        dispatch_main();
    }
}
