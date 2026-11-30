#import "BindingARM.h"
#import <IOSurface/IOSurface.h>
#import <CoreVideo/CoreVideo.h>

#include <xpc/xpc.h>
#include <unistd.h>
#include <stdio.h>
#include <string.h>

static N31Engine *engine;
static NSString *workspace;

static BOOL runShader(
    xpc_object_t message,
    NSString *pair
) {

    @synchronized(engine) {

        if(![pair hasPrefix:@"pair-"] ||
           pair.length!=7)
            return NO;

        NSInteger number=
            [[pair substringFromIndex:5] integerValue];

        if(number<1 || number>6 ||
           ![pair isEqualToString:
               [NSString stringWithFormat:@"pair-%02ld",
                   (long)number]])
            return NO;

        NSMutableArray<id<MTLTexture>> *textures=
            [NSMutableArray array];

        NSMutableSet *surfaceIDs=[NSMutableSet set];

        for(int i=0;i<4;i++) {

            char key[32],idkey[32];

            snprintf(key,sizeof(key),"surface%d",i);
            snprintf(idkey,sizeof(idkey),"id%d",i);

            xpc_object_t payload=
                xpc_dictionary_get_value(message,key);

            if(!payload)
                return NO;

            IOSurfaceRef ref=
                IOSurfaceLookupFromXPCObject(payload);

            if(!ref)
                return NO;

            BOOL rg=(i==0 || i==2);

            NSUInteger bpp=rg?4:8;

            uint32_t expectedFormat=rg?
                kCVPixelFormatType_TwoComponent16Half:
                kCVPixelFormatType_64RGBAHalf;

            IOSurfaceID sid=IOSurfaceGetID(ref);

            BOOL valid=
                IOSurfaceGetWidth(ref)==256 &&
                IOSurfaceGetHeight(ref)==256 &&
                IOSurfaceGetBytesPerElement(ref)==bpp &&
                IOSurfaceGetPixelFormat(ref)==expectedFormat &&
                xpc_dictionary_get_uint64(message,idkey)==sid &&
                ![surfaceIDs containsObject:@(sid)];

            if(!valid) {
                CFRelease(ref);
                return NO;
            }

            [surfaceIDs addObject:@(sid)];

            MTLTextureDescriptor *d=
                [MTLTextureDescriptor
                    texture2DDescriptorWithPixelFormat:
                        rg?MTLPixelFormatRG16Float:
                           MTLPixelFormatRGBA16Float
                    width:256
                    height:256
                    mipmapped:NO];

            d.storageMode=MTLStorageModeShared;

            d.usage=MTLTextureUsageShaderRead |
                    MTLTextureUsageShaderWrite;

            id<MTLTexture> t=
                [engine.device newTextureWithDescriptor:d
                    iosurface:ref plane:0];

            CFRelease(ref);

            if(!t || !t.iosurface ||
                IOSurfaceGetID(t.iosurface)!=sid)
                return NO;

            [textures addObject:t];

            printf("N35 ARM64 IMPORT: %s slot=%d id=%u\n",
                pair.UTF8String,i,sid);
        }

        NSString *folder=
            [[[workspace stringByAppendingPathComponent:@"pairs"]
                stringByAppendingPathComponent:pair]
                stringByAppendingPathComponent:@"consumer"];

        NSMutableArray *keep=[NSMutableArray array];

        id<MTLCommandBuffer> cmd=[engine begin];

        if(!cmd)
            return NO;

        // Reuse the exact native shader binding from V33.
        // No synthetic replacement shader.

        encodeNative(
            engine,
            cmd,
            2,
            folder,
            textures,
            NO,
            keep
        );

        [engine submit:cmd];

        // Transitional V34.9.3 synchronization.
        // Wait is in the ARM64 service, not the D3D12 caller.

        [cmd waitUntilCompleted];

        if(cmd.status!=MTLCommandBufferStatusCompleted) {

            NSLog(@"N35 GPU ERROR: %@",cmd.error);

            return NO;
        }

        printf("N35 REAL SHADER COMPLETE: %s "
               "shader=811d22a5c9d794db\n",
               pair.UTF8String);

        fflush(stdout);

        return YES;
    }
}

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=3)
            return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        workspace=@(argv[2]);

        engine=[[N31Engine alloc] init];

        if(!engine)
            return 2;

        NSString *path=
            [workspace stringByAppendingPathComponent:
                @"bin/consumer.metallib"];

        id<MTLComputePipelineState> p=
            pipeline(engine.device,path);

        if(!p || ![engine registerPipeline:p identifier:2])
            return 3;

        xpc_connection_t listener=
            xpc_connection_create_mach_service(
                argv[1],
                dispatch_get_main_queue(),
                XPC_CONNECTION_MACH_SERVICE_LISTENER);

        if(!listener)
            return 4;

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

                        const char *pair=
                            xpc_dictionary_get_string(message,"pair");

                        if(pair)
                            ok=runShader(message,@(pair));
                    }

                    xpc_dictionary_set_bool(reply,"ok",ok);

                    xpc_connection_send_message(peer,reply);
                }
            });

            xpc_connection_resume(peer);
        });

        xpc_connection_resume(listener);

        printf("N35 PERSISTENT REAL SHADER ENGINE READY: %s\n",
               engine.device.name.UTF8String);

        dispatch_main();
    }
}
