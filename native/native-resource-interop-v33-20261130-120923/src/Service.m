#import "BindingARM.h"
#import "Protocol.h"

@interface N33Service : NSObject
    <N33Protocol, NSXPCListenerDelegate>

@property(nonatomic,strong) N31Engine *engine;
@property(nonatomic,strong) NSString *root;
@property(nonatomic,strong) NSString *output;

@end

@implementation N33Service

- (BOOL)listener:(NSXPCListener *)listener
    shouldAcceptNewConnection:(NSXPCConnection *)connection {

    if(connection.effectiveUserIdentifier != getuid())
        return NO;

    connection.exportedInterface=interface33();
    connection.exportedObject=self;

    [connection resume];

    return YES;
}

- (void)consume:(int)pair
           rgba:(MTLSharedTextureHandle *)rgba
             rg:(MTLSharedTextureHandle *)rg
          event:(MTLSharedEventHandle *)event
          reply:(void (^)(BOOL,NSString *))reply {

    @synchronized(self) {
        @autoreleasepool {

            require(pair>=1 && pair<=6,@"Pair");

            id<MTLDevice> device=self.engine.device;

            require(rgba.device.registryID==device.registryID,
                    @"RGBA device");

            require(rg.device.registryID==device.registryID,
                    @"RG device");

            id<MTLTexture> a=
                [device newSharedTextureWithHandle:rgba];

            id<MTLTexture> b=
                [device newSharedTextureWithHandle:rg];

            id<MTLSharedEvent> ready=
                [device newSharedEventWithHandle:event];

            require(a && b && ready,@"Shared imports");

            require(a.width==256 && a.height==256 &&
                    a.pixelFormat==MTLPixelFormatRGBA16Float,
                    @"RGBA format");

            require(b.width==256 && b.height==256 &&
                    b.pixelFormat==MTLPixelFormatRG16Float,
                    @"RG format");

            NSString *name=[NSString stringWithFormat:
                @"pair-%02d",pair];

            NSString *p=[self.root stringByAppendingPathComponent:
                [@"pairs" stringByAppendingPathComponent:name]];

            NSString *c=[p
                stringByAppendingPathComponent:@"consumer"];

            NSString *out=[self.output
                stringByAppendingPathComponent:name];

            require([[NSFileManager defaultManager]
                createDirectoryAtPath:out
                withIntermediateDirectories:YES
                attributes:nil error:nil],@"Output directory");

            id<MTLTexture> finalRG=makeTexture(
                device,c,2,MTLPixelFormatRG16Float,4);

            id<MTLTexture> finalRGBA=makeTexture(
                device,c,3,MTLPixelFormatRGBA16Float,8);

            NSArray *resources=@[a,b,finalRG,finalRGBA];

            uint64_t base=(uint64_t)pair*100;

            for(NSUInteger i=0;i<resources.count;i++) {
                require([self.engine registerResource:resources[i]
                    identifier:base+i],@"Resource registration");
            }

            NSMutableArray *keep=[NSMutableArray array];

            id<MTLCommandBuffer> command=[self.engine begin];

            require(command!=nil,@"Native command buffer");

            // GPU-side dependency. No intermediate CPU wait.

            [command encodeWaitForEvent:ready value:1];

            encodeNative(
                self.engine,command,2,c,
                @[
                    [self.engine resource:base+1],
                    [self.engine resource:base],
                    [self.engine resource:base+2],
                    [self.engine resource:base+3]
                ],
                NO,keep
            );

            // Copies below are exclusively for final validation.

            id<MTLTexture> readA=makeTexture(
                device,[p stringByAppendingPathComponent:@"producer"],
                1,MTLPixelFormatRGBA16Float,8);

            id<MTLTexture> readB=makeTexture(
                device,[p stringByAppendingPathComponent:@"producer"],
                2,MTLPixelFormatRG16Float,4);

            id<MTLBlitCommandEncoder> blit=
                [command blitCommandEncoder];

            require(blit!=nil,@"Validation blit");

            copyTexture33(blit,a,readA);
            copyTexture33(blit,b,readB);

            [blit endEncoding];

            [self.engine submit:command];

            // Final validation wait only.

            [command waitUntilCompleted];

            require(command.status==
                MTLCommandBufferStatusCompleted,
                command.error.description ?: @"GPU");

            require(ready.signaledValue>=1,
                    @"GPU event dependency");

            saveTexture(readA,out,@"producer-1.bin",8);
            saveTexture(readB,out,@"producer-2.bin",4);

            saveTexture(finalRG,out,@"consumer-2.bin",4);
            saveTexture(finalRGBA,out,@"consumer-3.bin",8);

            for(NSUInteger i=0;i<resources.count;i++) {

                require([self.engine
                    unregisterResource:base+i],
                    @"Resource release");

                require([self.engine resource:base+i]==nil,
                        @"Registry cleanup");
            }

            printf("PAIR %02d ARM64 COMPLETE "
                   "| SHARED IMPORTS 2 "
                   "| RELEASED 4\n",pair);

            fflush(stdout);

            reply(YES,@"ARM64 GPU COMPLETE");
        }
    }
}

@end

int main(int argc,const char *argv[]) {
    @autoreleasepool {

        if(argc!=4) return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        N33Service *service=[N33Service new];

        service.engine=[[N31Engine alloc] init];

        require(service.engine!=nil,@"Native engine");

        service.root=@(argv[2]);
        service.output=@(argv[3]);

        id<MTLComputePipelineState> p=pipeline(
            service.engine.device,
            [service.root stringByAppendingPathComponent:
                @"811d22a5c9d794db.metallib"]
        );

        require([service.engine
            registerPipeline:p identifier:2],
            @"Persistent consumer PSO");

        NSXPCListener *listener=
            [[NSXPCListener alloc]
                initWithMachServiceName:@(argv[1])];

        listener.delegate=service;

        [listener resume];

        printf("ARM64 SERVICE READY\n");

        [[NSRunLoop currentRunLoop] run];
    }

    return 0;
}
