#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <IOSurface/IOSurface.h>
#import <CoreVideo/CoreVideo.h>
#import <objc/runtime.h>

#include <xpc/xpc.h>
#include <dlfcn.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef id<MTLTexture> (*TextureFn)(
    id,SEL,MTLTextureDescriptor *
);

static TextureFn original=NULL;
static BOOL reserved[2]={NO,NO};
static __thread int inside=0;

static void sendSurface(
    IOSurfaceRef surface,
    NSString *name
) {
    const char *r=getenv("N34_MARKERS");
    const char *s=getenv("N34_SERVICE");

    if(!r || !s) return;

    NSString *root=@(r);
    NSString *service=@(s);

    CFRetain(surface);

    dispatch_async(
        dispatch_get_global_queue(
            QOS_CLASS_USER_INITIATED,0),
        ^{
        @autoreleasepool {

            NSString *ready=[root
                stringByAppendingPathComponent:
                    [@"ready-" stringByAppendingString:name]];

            NSString *ack=[root
                stringByAppendingPathComponent:
                    [@"ack-" stringByAppendingString:name]];

            BOOL completed=NO;

            for(int i=0;i<150;i++) {

                if([[NSFileManager defaultManager]
                    fileExistsAtPath:ready]) {

                    completed=YES;
                    break;
                }

                usleep(100000);
            }

            if(completed) {

                xpc_connection_t connection=
                    xpc_connection_create_mach_service(
                        service.UTF8String,NULL,0);

                if(connection) {

                    xpc_connection_set_event_handler(
                        connection,^(xpc_object_t e){});

                    xpc_connection_resume(connection);

                    xpc_object_t message=
                        xpc_dictionary_create(NULL,NULL,0);

                    xpc_object_t payload=
                        IOSurfaceCreateXPCObject(surface);

                    if(payload) {

                        xpc_dictionary_set_value(
                            message,"surface",payload);

                        xpc_dictionary_set_string(
                            message,"name",name.UTF8String);

                        xpc_dictionary_set_uint64(
                            message,"surface_id",
                            IOSurfaceGetID(surface));

                        xpc_object_t reply=
                            xpc_connection_send_message_with_reply_sync(
                                connection,message);

                        BOOL ok=reply &&
                            xpc_get_type(reply)==XPC_TYPE_DICTIONARY &&
                            xpc_dictionary_get_bool(reply,"ok");

                        if(ok) {

                            [[NSData data]
                                writeToFile:ack atomically:YES];

                            fprintf(stderr,
                                "N348 XPC ROUNDTRIP ACK: %s\n",
                                name.UTF8String);
                        }

                        if(reply) xpc_release(reply);
                        xpc_release(payload);
                    }

                    xpc_release(message);

                    xpc_connection_cancel(connection);
                    xpc_release(connection);
                }
            }

            CFRelease(surface);

        }
    });
}

static id<MTLTexture> textureHook(
    id object,SEL selector,
    MTLTextureDescriptor *d
) {
    if(inside || !d)
        return original(object,selector,d);

    BOOL rg=d.pixelFormat==MTLPixelFormatRG16Float;

    BOOL rgba=d.pixelFormat==
        MTLPixelFormatRGBA16Float;

    if(!(rg || rgba) ||
        d.width!=256 ||
        d.height!=256 ||
        d.depth!=1 ||
        d.arrayLength!=1 ||
        d.mipmapLevelCount!=1 ||
        d.sampleCount!=1 ||
        d.textureType!=MTLTextureType2D ||
        d.storageMode!=MTLStorageModeShared ||
        d.usage!=23)
        return original(object,selector,d);

    Dl_info info={0};

    dladdr(__builtin_return_address(0),&info);

    const char *caller=info.dli_fname;

    if(!caller ||
        !strstr(caller,
            "/D3DMetal.framework/Versions/A/D3DMetal"))
        return original(object,selector,d);

    int index=rg?0:1;

    @synchronized([NSObject class]) {

        if(reserved[index])
            return original(object,selector,d);

        NSUInteger bpp=rg?4:8;

        uint32_t format=rg?
            kCVPixelFormatType_TwoComponent16Half:
            kCVPixelFormatType_64RGBAHalf;

        size_t row=IOSurfaceAlignProperty(
            kIOSurfaceBytesPerRow,256*bpp);

        size_t size=IOSurfaceAlignProperty(
            kIOSurfaceAllocSize,row*256);

        NSDictionary *properties=@{
            (id)kIOSurfaceWidth:@256,
            (id)kIOSurfaceHeight:@256,
            (id)kIOSurfaceBytesPerElement:@(bpp),
            (id)kIOSurfaceBytesPerRow:@(row),
            (id)kIOSurfaceAllocSize:@(size),
            (id)kIOSurfacePixelFormat:@(format)
        };

        IOSurfaceRef surface=IOSurfaceCreate(
            (CFDictionaryRef)properties);

        if(!surface) {

            fprintf(stderr,"N348 IOSURFACE CREATE REFUSED\n");

            return original(object,selector,d);
        }

        inside=1;

        id<MTLTexture> replacement=nil;

        @try {

            replacement=[(id<MTLDevice>)object
                newTextureWithDescriptor:d
                iosurface:surface plane:0];

        } @catch(NSException *exception) {

            NSLog(@"N348 TEXTURE REFUSED: %@",exception);
        }

        inside=0;

        BOOL valid=replacement &&
            replacement.width==d.width &&
            replacement.height==d.height &&
            replacement.pixelFormat==d.pixelFormat &&
            replacement.textureType==d.textureType &&
            replacement.storageMode==d.storageMode &&
            replacement.cpuCacheMode==d.cpuCacheMode &&
            (d.hazardTrackingMode==MTLHazardTrackingModeDefault ||
             replacement.hazardTrackingMode==d.hazardTrackingMode) &&
            replacement.usage==d.usage &&
            replacement.mipmapLevelCount==1 &&
            replacement.sampleCount==1 &&
            replacement.iosurface &&
            IOSurfaceGetID(replacement.iosurface)==
                IOSurfaceGetID(surface);

        if(!valid) {

            [replacement release];
            CFRelease(surface);

            fprintf(stderr,
                "N348 DESCRIPTOR CONTRACT REFUSED\n");

            return original(object,selector,d);
        }

        reserved[index]=YES;

        NSString *name=rg?@"RG16_FLOAT":@"RGBA16_FLOAT";

        fprintf(stderr,
            "N348 IOSURFACE ALLOCATION: %s "
            "id=%u storage=%lu usage=%lu\n",
            name.UTF8String,
            IOSurfaceGetID(surface),
            (unsigned long)replacement.storageMode,
            (unsigned long)replacement.usage);

        fflush(stderr);

        sendSurface(surface,name);

        CFRelease(surface);

        return replacement;
    }
}

__attribute__((constructor))
static void initialize(void) {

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

        original=(TextureFn)method_getImplementation(method);

        class_replaceMethod(
            cls,selector,(IMP)textureHook,
            method_getTypeEncoding(method));

        fprintf(stderr,
            "N348 ADAPTER LOADED: %s\n",
            class_getName(cls));

        fflush(stderr);
    }
}
