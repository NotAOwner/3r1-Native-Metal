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
static unsigned reserved[2]={0,0};
static __thread int inside=0;

#include "BatchTransport.inc"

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

        if(reserved[index]>=2)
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

        unsigned ordinal=reserved[index]++;

        NSString *name=rg?
        (ordinal==0?@"input-rg":@"output-rg"):
        (ordinal==0?@"input-rgba":@"output-rgba");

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
