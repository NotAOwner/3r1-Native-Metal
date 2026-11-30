#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <IOSurface/IOSurface.h>
#import <objc/runtime.h>

#include <mach-o/dyld.h>
#include <pthread.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <stdint.h>

typedef struct {
    Class cls;
    SEL sel;
    IMP original;
} Hook;

static Hook hooks[128];
static unsigned hookCount=0;

static pthread_mutex_t lock=
    PTHREAD_MUTEX_INITIALIZER;

static void install(
    Class cls,
    SEL selector,
    IMP replacement
) {

    if(!cls) return;

    pthread_mutex_lock(&lock);

    for(unsigned i=0;i<hookCount;i++) {

        if(hooks[i].cls==cls &&
           hooks[i].sel==selector) {

            pthread_mutex_unlock(&lock);
            return;
        }
    }

    Method method=class_getInstanceMethod(
        cls,selector
    );

    if(!method || hookCount>=128) {

        pthread_mutex_unlock(&lock);
        return;
    }

    IMP original=method_getImplementation(method);

    if(original==replacement) {

        pthread_mutex_unlock(&lock);
        return;
    }

    hooks[hookCount++]=(Hook){
        cls,selector,original
    };

    const char *types=method_getTypeEncoding(method);

    class_replaceMethod(
        cls,selector,replacement,types
    );

    pthread_mutex_unlock(&lock);

    fprintf(stderr,
        "N347 HOOK: %s %s\n",
        class_getName(cls),
        sel_getName(selector));

    fflush(stderr);
}

static IMP findOriginal(id object,SEL selector) {

    IMP result=NULL;

    pthread_mutex_lock(&lock);

    for(Class cls=object_getClass(object);
        cls && !result;
        cls=class_getSuperclass(cls)) {

        for(unsigned i=0;i<hookCount;i++) {

            if(hooks[i].cls==cls &&
               hooks[i].sel==selector) {

                result=hooks[i].original;

                break;
            }
        }
    }

    pthread_mutex_unlock(&lock);

    if(!result) {
        fprintf(stderr,"N347 ORIGINAL IMP MISSING\n");
        abort();
    }

    return result;
}

static const char *imageFor(void *address) {

    Dl_info info={0};

    if(dladdr(address,&info) && info.dli_fname)
        return info.dli_fname;

    return "unknown";
}

static void observeTexture(
    const char *route,
    MTLTextureDescriptor *d,
    id<MTLTexture> t,
    void *caller
) {

    if(!d) return;

    if(d.width!=256 || d.height!=256)
        return;

    BOOL rg=d.pixelFormat==MTLPixelFormatRG16Float;
    BOOL rgba=d.pixelFormat==MTLPixelFormatRGBA16Float;

    fprintf(stderr,
        "N347 TEXTURE "
        "route=%s "
        "format=%lu "
        "target=%s "
        "size=%lux%lu "
        "storage=%lu "
        "usage=%lu "
        "mips=%lu "
        "samples=%lu "
        "class=%s "
        "shareable=%d "
        "caller=%s\n",
        route,
        (unsigned long)d.pixelFormat,
        rg?"RG16":rgba?"RGBA16":"OTHER",
        (unsigned long)d.width,
        (unsigned long)d.height,
        (unsigned long)d.storageMode,
        (unsigned long)d.usage,
        (unsigned long)d.mipmapLevelCount,
        (unsigned long)d.sampleCount,
        t?class_getName(object_getClass(t)):"nil",
        t?(int)t.isShareable:0,
        imageFor(caller));

    fflush(stderr);
}

typedef id (*OneArg)(id,SEL,id);

typedef id (*OffsetArg)(
    id,SEL,id,NSUInteger
);

typedef id (*BufferTextureArg)(
    id,SEL,id,NSUInteger,NSUInteger
);

typedef id (*SurfaceArg)(
    id,SEL,id,IOSurfaceRef,NSUInteger
);

static id deviceTexture(
    id object,SEL selector,
    MTLTextureDescriptor *d
) {

    OneArg f=(OneArg)findOriginal(object,selector);

    id<MTLTexture> t=f(object,selector,d);

    observeTexture(
        "DEVICE",d,t,
        __builtin_return_address(0)
    );

    return t;
}

static id heapTexture(
    id object,SEL selector,
    MTLTextureDescriptor *d
) {

    OneArg f=(OneArg)findOriginal(object,selector);

    id<MTLTexture> t=f(object,selector,d);

    observeTexture(
        "HEAP",d,t,
        __builtin_return_address(0)
    );

    return t;
}

static id heapTextureOffset(
    id object,SEL selector,
    MTLTextureDescriptor *d,
    NSUInteger offset
) {

    OffsetArg f=(OffsetArg)findOriginal(object,selector);

    id<MTLTexture> t=f(
        object,selector,d,offset
    );

    observeTexture(
        "HEAP_OFFSET",d,t,
        __builtin_return_address(0)
    );

    if(d.width==256 && d.height==256) {

        fprintf(stderr,
            "N347 HEAP OFFSET: %lu\n",
            (unsigned long)offset);
    }

    return t;
}

static id bufferTexture(
    id object,SEL selector,
    MTLTextureDescriptor *d,
    NSUInteger offset,
    NSUInteger row
) {

    BufferTextureArg f=
        (BufferTextureArg)findOriginal(object,selector);

    id<MTLTexture> t=f(
        object,selector,d,offset,row
    );

    observeTexture(
        "BUFFER",d,t,
        __builtin_return_address(0)
    );

    return t;
}

static id surfaceTexture(
    id object,SEL selector,
    MTLTextureDescriptor *d,
    IOSurfaceRef surface,
    NSUInteger plane
) {

    SurfaceArg f=
        (SurfaceArg)findOriginal(object,selector);

    id<MTLTexture> t=f(
        object,selector,d,surface,plane
    );

    observeTexture(
        "IOSURFACE",d,t,
        __builtin_return_address(0)
    );

    return t;
}

static void watchBuffer(id buffer) {

    if(!buffer) return;

    install(
        object_getClass(buffer),
        @selector(newTextureWithDescriptor:
                  offset:bytesPerRow:),
        (IMP)bufferTexture
    );
}

static id newBuffer(
    id object,SEL selector,
    NSUInteger length,
    MTLResourceOptions options
) {

    typedef id (*Fn)(
        id,SEL,NSUInteger,MTLResourceOptions
    );

    Fn f=(Fn)findOriginal(object,selector);

    id buffer=f(object,selector,length,options);

    watchBuffer(buffer);

    return buffer;
}

static id newHeap(
    id object,SEL selector,
    MTLHeapDescriptor *descriptor
) {

    OneArg f=(OneArg)findOriginal(object,selector);

    id<MTLHeap> heap=f(
        object,selector,descriptor
    );

    if(heap) {

        Class cls=object_getClass(heap);

        install(
            cls,
            @selector(newTextureWithDescriptor:),
            (IMP)heapTexture
        );

        install(
            cls,
            @selector(newTextureWithDescriptor:offset:),
            (IMP)heapTextureOffset
        );

        install(
            cls,
            @selector(newBufferWithLength:options:),
            (IMP)newBuffer
        );
    }

    return heap;
}

__attribute__((visibility("default")))
void n347_snapshot(void) {

    fprintf(stderr,"N347 IMAGE SNAPSHOT BEGIN\n");

    uint32_t count=_dyld_image_count();

    for(uint32_t i=0;i<count;i++) {

        const char *name=_dyld_get_image_name(i);

        if(!name) continue;

        if(strcasestr(name,"d3dmetal") ||
           strcasestr(name,"vkd3d") ||
           strcasestr(name,"moltenvk") ||
           strcasestr(name,"dxmt") ||
           strcasestr(name,"d3d12") ||
           strcasestr(name,"dxgi") ||
           strcasestr(name,"AGXMetal")) {

            fprintf(stderr,
                "N347 IMAGE: %s\n",name);
        }
    }

    fprintf(stderr,"N347 IMAGE SNAPSHOT END\n");

    fflush(stderr);
}

__attribute__((constructor))
static void initialize(void) {

    @autoreleasepool {

        id<MTLDevice> device=
            MTLCreateSystemDefaultDevice();

        if(!device) {
            fprintf(stderr,"N347 DEVICE MISSING\n");
            return;
        }

        Class cls=object_getClass(device);

        fprintf(stderr,
            "N347 OBSERVER LOADED "
            "device=%s class=%s\n",
            device.name.UTF8String,
            class_getName(cls));

        install(
            cls,
            @selector(newTextureWithDescriptor:),
            (IMP)deviceTexture
        );

        install(
            cls,
            @selector(newTextureWithDescriptor:
                      iosurface:plane:),
            (IMP)surfaceTexture
        );

        install(
            cls,
            @selector(newHeapWithDescriptor:),
            (IMP)newHeap
        );

        install(
            cls,
            @selector(newBufferWithLength:options:),
            (IMP)newBuffer
        );

        fflush(stderr);
    }
}
