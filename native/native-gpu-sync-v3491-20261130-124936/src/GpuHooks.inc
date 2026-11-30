#import "Protocol.h"

static NSMutableDictionary *targets;

static char commandKey;
static char surfaceKey;

typedef id (*Factory0)(id,SEL);
typedef id (*Factory1)(id,SEL,id);

typedef void (*EndFn)(id,SEL);

static Factory0 originalBlit;
static Factory1 originalBlitDesc;
static EndFn originalEnd;

typedef void (*CopyFn)(
    id,SEL,id<MTLBuffer>,
    NSUInteger,NSUInteger,NSUInteger,
    MTLSize,id<MTLTexture>,
    NSUInteger,NSUInteger,MTLOrigin
);

typedef void (*CopyOptionsFn)(
    id,SEL,id<MTLBuffer>,
    NSUInteger,NSUInteger,NSUInteger,
    MTLSize,id<MTLTexture>,
    NSUInteger,NSUInteger,MTLOrigin,
    MTLBlitOption
);

static CopyFn originalCopy;
static CopyOptionsFn originalCopyOptions;

// Replace V34.8 file-marker transport with registration.

static void sendSurface(
    IOSurfaceRef surface,NSString *name
) {

    @synchronized(targets) {

        targets[@(IOSurfaceGetID(surface))]=name;
    }

    fprintf(stderr,"N349 REGISTER SURFACE: %s id=%u\n",
            name.UTF8String,IOSurfaceGetID(surface));

    fflush(stderr);
}

static void markTexture(
    id encoder,id<MTLTexture> texture
) {

    IOSurfaceRef surface=texture.iosurface;

    if(!surface && texture.parentTexture)
        surface=texture.parentTexture.iosurface;

    if(!surface)
        return;

    NSString *name=nil;

    @synchronized(targets) {

        name=[[targets objectForKey:
            @(IOSurfaceGetID(surface))] retain];
    }

    if(!name)
        return;

    objc_setAssociatedObject(
        encoder,&surfaceKey,
        (id)surface,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    fprintf(stderr,
        "N349 TARGET GPU UPLOAD: %s\n",
        name.UTF8String);

    [name release];
}

static void copyHook(
    id obj,SEL sel,id<MTLBuffer> source,
    NSUInteger offset,NSUInteger row,NSUInteger image,
    MTLSize size,id<MTLTexture> destination,
    NSUInteger slice,NSUInteger level,MTLOrigin origin
) {

    originalCopy(obj,sel,source,offset,row,image,
        size,destination,slice,level,origin);

    markTexture(obj,destination);
}

static void copyOptionsHook(
    id obj,SEL sel,id<MTLBuffer> source,
    NSUInteger offset,NSUInteger row,NSUInteger image,
    MTLSize size,id<MTLTexture> destination,
    NSUInteger slice,NSUInteger level,MTLOrigin origin,
    MTLBlitOption options
) {

    originalCopyOptions(obj,sel,source,offset,row,image,
        size,destination,slice,level,origin,options);

    markTexture(obj,destination);
}

static id blitHook(id obj,SEL sel) {

    id encoder=originalBlit(obj,sel);

    if(encoder)
        objc_setAssociatedObject(
            encoder,&commandKey,obj,
            OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    return encoder;
}

static id blitDescHook(id obj,SEL sel,id descriptor) {

    id encoder=originalBlitDesc(obj,sel,descriptor);

    if(encoder)
        objc_setAssociatedObject(
            encoder,&commandKey,obj,
            OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    return encoder;
}

static BOOL scheduleNative(
    id<MTLCommandBuffer> command,
    IOSurfaceRef surface,
    NSString *name
) {

    const char *service=getenv("N34_SERVICE");

    if(!service)
        return NO;

    id<MTLSharedEvent> event=
        [command.device newSharedEvent];

    if(!event)
        return NO;

    MTLSharedEventHandle *handle=
        [event newSharedEventHandle];

    if(!handle) {

        [event release];
        return NO;
    }

    NSXPCConnection *connection=
        [[NSXPCConnection alloc]
            initWithMachServiceName:@(service)
            options:0];

    connection.remoteObjectInterface=interface349();

    [connection resume];

    dispatch_semaphore_t ready=
        dispatch_semaphore_create(0);

    __block BOOL accepted=NO;

    id<N349Protocol> proxy=
        [connection remoteObjectProxyWithErrorHandler:
            ^(NSError *error) {

                NSLog(@"N349 XPC ERROR: %@",error);
                dispatch_semaphore_signal(ready);
            }];

    [proxy scheduleSurface:(IOSurface *)surface
                      name:name
                     event:handle
                     reply:^(BOOL ok) {

        accepted=ok;

        // Submission acknowledgement, NOT GPU completion.
        dispatch_semaphore_signal(ready);
    }];

    long result=dispatch_semaphore_wait(
        ready,dispatch_time(
            DISPATCH_TIME_NOW,5LL*NSEC_PER_SEC));

    if(result!=0 || !accepted) {

        fprintf(stderr,"N349 SUBMISSION FAILED\n");
        fflush(stderr);

        // Abort isolated probe rather than risk
        // leaving a cross-process GPU event blocked.
        event.signaledValue=2;

        _exit(90);
    }

    // Encoder has ended. Insert GPU dependencies
    // into the actual D3DMetal command buffer.

    [command encodeSignalEvent:event value:1];
    [command encodeWaitForEvent:event value:2];

    fprintf(stderr,"N349 GPU CHAIN INSERTED: %s\n",
            name.UTF8String);

    fflush(stderr);

    // Emergency release only on timeout.
    // Any activation invalidates this experiment.

    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW,12LL*NSEC_PER_SEC),
        dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),
        ^{
            if(event.signaledValue<2) {

                fprintf(stderr,"N349 WATCHDOG ACTIVATED\n");
                fflush(stderr);

                event.signaledValue=2;
            }
        });

    [connection invalidate];
    [connection release];

    [handle release];
    [event release];

    return YES;
}

static void endHook(id obj,SEL sel) {

    id<MTLCommandBuffer> command=
        [objc_getAssociatedObject(
            obj,&commandKey) retain];

    IOSurfaceRef surface=(IOSurfaceRef)
        objc_getAssociatedObject(obj,&surfaceKey);

    if(surface)
        CFRetain(surface);

    objc_setAssociatedObject(
        obj,&commandKey,nil,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    objc_setAssociatedObject(
        obj,&surfaceKey,nil,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    originalEnd(obj,sel);

    if(command && surface) {

        NSString *name=nil;

        @synchronized(targets) {

            NSNumber *key=@(IOSurfaceGetID(surface));

            name=[[targets objectForKey:key] retain];

            if(name)
                [targets removeObjectForKey:key];
        }

        if(name) {

            if(!scheduleNative(command,surface,name)) {

                fprintf(stderr,
                    "N349 GPU EVENT SETUP FAILED\n");

                _exit(91);
            }

            [name release];
        }
    }

    if(surface)
        CFRelease(surface);

    [command release];
}

static IMP replaceMethod(
    Class cls,SEL selector,IMP hook
) {

    Method m=class_getInstanceMethod(cls,selector);

    if(!m)
        return NULL;

    IMP previous=method_getImplementation(m);

    class_replaceMethod(
        cls,selector,hook,
        method_getTypeEncoding(m));

    return previous;
}

static void installGpuHooks(id<MTLDevice> device) {

    targets=[NSMutableDictionary new];

    // Discover the actual concrete AGX classes.

    id<MTLCommandQueue> queue=
        [device newCommandQueue];

    id<MTLCommandBuffer> command=[queue commandBuffer];

    id<MTLBlitCommandEncoder> encoder=
        [command blitCommandEncoder];

    if(!queue || !command || !encoder) {

        fprintf(stderr,"N349 HOOK DISCOVERY FAILED\n");
        _exit(92);
    }

    Class commandClass=object_getClass(command);
    Class encoderClass=object_getClass(encoder);

    [encoder endEncoding];

    originalBlit=(Factory0)replaceMethod(
        commandClass,
        @selector(blitCommandEncoder),
        (IMP)blitHook);

    originalBlitDesc=(Factory1)replaceMethod(
        commandClass,
        NSSelectorFromString(
            @"blitCommandEncoderWithDescriptor:"),
        (IMP)blitDescHook);

    originalCopy=(CopyFn)replaceMethod(
        encoderClass,
        @selector(copyFromBuffer:
            sourceOffset:
            sourceBytesPerRow:
            sourceBytesPerImage:
            sourceSize:
            toTexture:
            destinationSlice:
            destinationLevel:
            destinationOrigin:),
        (IMP)copyHook);

    originalCopyOptions=(CopyOptionsFn)replaceMethod(
        encoderClass,
        @selector(copyFromBuffer:
            sourceOffset:
            sourceBytesPerRow:
            sourceBytesPerImage:
            sourceSize:
            toTexture:
            destinationSlice:
            destinationLevel:
            destinationOrigin:
            options:),
        (IMP)copyOptionsHook);

    originalEnd=(EndFn)replaceMethod(
        encoderClass,
        @selector(endEncoding),
        (IMP)endHook);

    if(!originalBlit || !originalEnd ||
       (!originalCopy && !originalCopyOptions)) {

        fprintf(stderr,"N349 REQUIRED HOOK MISSING\n");
        _exit(93);
    }

    printf("N349 GPU HOOKS READY: %s %s\n",
        class_getName(commandClass),
        class_getName(encoderClass));

    fflush(stdout);

    [queue release];
}
