#import "BindingX86.h"
#import "Protocol.h"

static id<MTLTexture> sharedTexture(
    id<MTLDevice> device,
    MTLPixelFormat format
) {
    MTLTextureDescriptor *d=
        [MTLTextureDescriptor
            texture2DDescriptorWithPixelFormat:format
            width:256 height:256 mipmapped:NO];

    d.storageMode=MTLStorageModePrivate;

    d.hazardTrackingMode=MTLHazardTrackingModeTracked;

    d.usage=MTLTextureUsageShaderRead |
            MTLTextureUsageShaderWrite;

    id<MTLTexture> t=
        [device newSharedTextureWithDescriptor:d];

    require(t!=nil,@"Shareable texture allocation");

    return t;
}

int main(int argc,const char *argv[]) {
    @autoreleasepool {

        if(argc!=3) return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        NSString *root=@(argv[2]);

        id<MTLDevice> device=
            MTLCreateSystemDefaultDevice();

        require(device!=nil,@"Producer GPU");

        id<MTLCommandQueue> queue=[device newCommandQueue];

        require(queue!=nil,@"Producer queue");

        id<MTLComputePipelineState> p=pipeline(
            device,[root stringByAppendingPathComponent:
                @"ddff4833d895caf0.metallib"]
        );

        NSXPCConnection *connection=
            [[NSXPCConnection alloc]
                initWithMachServiceName:@(argv[1])
                options:0];

        connection.remoteObjectInterface=interface33();

        [connection resume];

        for(int pair=1;pair<=6;pair++) {
            @autoreleasepool {

                NSString *folder=[root
                    stringByAppendingPathComponent:
                    [NSString stringWithFormat:
                        @"pairs/pair-%02d/producer",pair]];

                id<MTLTexture> input=makeTexture(
                    device,folder,0,MTLPixelFormatRG32Float,8);

                id<MTLTexture> initialA=makeTexture(
                    device,folder,1,MTLPixelFormatRGBA16Float,8);

                id<MTLTexture> initialB=makeTexture(
                    device,folder,2,MTLPixelFormatRG16Float,4);

                id<MTLTexture> a=sharedTexture(
                    device,MTLPixelFormatRGBA16Float);

                id<MTLTexture> b=sharedTexture(
                    device,MTLPixelFormatRG16Float);

                MTLSharedTextureHandle *ha=
                    [a newSharedTextureHandle];

                MTLSharedTextureHandle *hb=
                    [b newSharedTextureHandle];

                id<MTLSharedEvent> event=
                    [device newSharedEvent];

                require(ha && hb && event,@"Shared handles");

                MTLSharedEventHandle *he=
                    [event newSharedEventHandle];

                require(he!=nil,@"Event handle");

                id<MTLCommandBuffer> cmd=[queue commandBuffer];

                require(cmd!=nil,@"Producer command");

                // Initial snapshot upload only.

                id<MTLBlitCommandEncoder> blit=
                    [cmd blitCommandEncoder];

                require(blit!=nil,@"Initial blit");

                copyTexture33(blit,initialA,a);
                copyTexture33(blit,initialB,b);

                [blit endEncoding];

                NSMutableArray *keep=[NSMutableArray array];

                encode(device,cmd,p,folder,
                       @[input,a,b],YES,keep,nil);

                [cmd encodeSignalEvent:event value:1];

                [cmd commit];

                // Send handles, not texture bytes.

                dispatch_semaphore_t finished=
                    dispatch_semaphore_create(0);

                __block BOOL success=NO;

                id<N33Protocol> proxy=
                    [connection remoteObjectProxyWithErrorHandler:
                    ^(NSError *error) {

                        NSLog(@"XPC ERROR: %@",error);

                        dispatch_semaphore_signal(finished);
                    }];

                [proxy consume:pair
                          rgba:ha
                            rg:hb
                         event:he
                         reply:^(BOOL ok,NSString *message) {

                    success=ok;

                    NSLog(@"%@",message);

                    dispatch_semaphore_signal(finished);
                }];

                long status=dispatch_semaphore_wait(
                    finished,
                    dispatch_time(DISPATCH_TIME_NOW,
                                  30LL*NSEC_PER_SEC)
                );

                require(status==0 && success,
                        @"ARM64 service completion");

                // Producer completion checked after consumer.

                [cmd waitUntilCompleted];

                require(cmd.status==
                    MTLCommandBufferStatusCompleted,
                    @"Producer GPU completion");

                printf("PAIR %02d X86_64 -> ARM64 PASS\n",pair);
            }
        }

        [connection invalidate];

        printf("CROSS ARCHITECTURE COMPLETE\n");

        return 0;
    }
}
