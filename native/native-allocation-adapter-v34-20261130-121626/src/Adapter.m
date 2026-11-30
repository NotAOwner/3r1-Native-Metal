#import "Protocol.h"
#import <objc/runtime.h>
#include <dlfcn.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

static IMP originalTexture=NULL;

static BOOL reserved[2]={NO,NO};

static __thread int inside=0;

typedef id<MTLTexture> (*TextureFn)(
    id,SEL,MTLTextureDescriptor *
);

static void sendTexture(
    MTLSharedTextureHandle *handle,
    NSString *name
) {

    const char *root=getenv("N34_MARKERS");
    const char *service=getenv("N34_SERVICE");

    if(!root || !service) return;

    NSString *folder=@(root);
    NSString *serviceName=@(service);

    dispatch_async(
        dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),
        ^{

        @autoreleasepool {

            NSString *ready=[folder stringByAppendingPathComponent:
                [@"ready-" stringByAppendingString:name]];

            NSString *ack=[folder stringByAppendingPathComponent:
                [@"ack-" stringByAppendingString:name]];

            BOOL readyFound=NO;

            for(int i=0;i<300;i++) {

                if([[NSFileManager defaultManager]
                    fileExistsAtPath:ready]) {

                    readyFound=YES;
                    break;
                }

                usleep(100000);
            }

            if(!readyFound) return;

            NSXPCConnection *connection=
                [[NSXPCConnection alloc]
                    initWithMachServiceName:serviceName
                    options:0];

            connection.remoteObjectInterface=interface34();

            [connection resume];

            dispatch_semaphore_t done=
                dispatch_semaphore_create(0);

            __block BOOL success=NO;

            id<N34Protocol> proxy=
                [connection remoteObjectProxyWithErrorHandler:
                ^(NSError *error) {

                    NSLog(@"N34 XPC ERROR: %@",error);
                    dispatch_semaphore_signal(done);
                }];

            [proxy inspect:handle
                      name:name
                     reply:^(BOOL ok) {

                success=ok;
                dispatch_semaphore_signal(done);
            }];

            long status=dispatch_semaphore_wait(
                done,
                dispatch_time(DISPATCH_TIME_NOW,
                              10LL*NSEC_PER_SEC));

            if(status==0 && success) {

                [[NSData data]
                    writeToFile:ack atomically:YES];

                fprintf(stderr,
                    "N34 CROSS PROCESS PASS: %s\n",
                    name.UTF8String);
            }

            [connection invalidate];
            [connection release];

        }
    });
}

static id<MTLTexture> hookedTexture(
    id object,
    SEL selector,
    MTLTextureDescriptor *descriptor
) {

    TextureFn original=(TextureFn)originalTexture;

    if(inside || !descriptor)
        return original(object,selector,descriptor);

    BOOL rg=descriptor.pixelFormat==MTLPixelFormatRG16Float;

    BOOL rgba=
        descriptor.pixelFormat==MTLPixelFormatRGBA16Float;

    if(!(rg || rgba) ||
        descriptor.width!=256 ||
        descriptor.height!=256 ||
        descriptor.mipmapLevelCount!=1 ||
        descriptor.sampleCount!=1 ||
        descriptor.textureType!=MTLTextureType2D ||
        descriptor.storageMode!=MTLStorageModePrivate) {

        return original(object,selector,descriptor);
    }

    Dl_info info={0};

    dladdr(__builtin_return_address(0),&info);

    const char *image=info.dli_fname?
        info.dli_fname:"unknown";

    fprintf(stderr,
        "N34 ALLOCATION CANDIDATE: format=%lu caller=%s\n",
        (unsigned long)descriptor.pixelFormat,image);

    // Only substitute a matching D3DMetal allocation.

    if(!strstr(image,"D3DMetal"))
        return original(object,selector,descriptor);

    int index=rg?0:1;

    @synchronized([NSObject class]) {

        if(reserved[index])
            return original(object,selector,descriptor);

        inside=1;

        id<MTLTexture> texture=nil;

        MTLSharedTextureHandle *handle=nil;

        @try {

            texture=[(id<MTLDevice>)object
                newSharedTextureWithDescriptor:descriptor];

            if(texture &&
                texture.pixelFormat==descriptor.pixelFormat &&
                texture.width==descriptor.width &&
                texture.height==descriptor.height &&
                texture.storageMode==descriptor.storageMode &&
                texture.textureType==descriptor.textureType &&
                (texture.usage & descriptor.usage)==descriptor.usage) {

                handle=[texture newSharedTextureHandle];
            }

        } @catch(NSException *exception) {

            NSLog(@"N34 SHARING REFUSED: %@",exception);
        }

        inside=0;

        if(!texture || !handle) {

            [texture release];

            fprintf(stderr,"N34 SUBSTITUTION REFUSED\n");

            return original(object,selector,descriptor);
        }

        reserved[index]=YES;

        NSString *name=rg?@"RG16_FLOAT":@"RGBA16_FLOAT";

        fprintf(stderr,
            "N34 SHARED ALLOCATION: %s\n",
            name.UTF8String);

        sendTexture(handle,name);

        [handle release];

        // Preserve newTexture method ownership.

        return texture;
    }
}

__attribute__((constructor))
static void installAdapter(void) {

    if(!getenv("N34_MARKERS") ||
        !getenv("N34_SERVICE"))
        return;

    @autoreleasepool {

        id<MTLDevice> device=MTLCreateSystemDefaultDevice();

        if(!device) return;

        Class cls=object_getClass(device);

        SEL selector=@selector(newTextureWithDescriptor:);

        Method method=class_getInstanceMethod(cls,selector);

        if(!method) return;

        originalTexture=method_getImplementation(method);

        if(!class_addMethod(cls,selector,
            (IMP)hookedTexture,
            method_getTypeEncoding(method))) {

            method_setImplementation(
                method,(IMP)hookedTexture);
        }

        fprintf(stderr,
            "N34 ADAPTER LOADED: pid=%d class=%s\n",
            getpid(),class_getName(cls));
    }
}
