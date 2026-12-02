#import "N40Buffers.h"

#include <stdlib.h>

static void require(BOOL ok,NSString *message) {

    if(!ok) {

        fprintf(stderr,
            "REFUSED: %s\n",
            message.UTF8String);

        exit(1);
    }
}

int main(int argc,char **argv) {

    @autoreleasepool {

        setbuf(stdout,NULL);

        require(argc==2,@"Metal library path");

        id<MTLDevice> device=MTLCreateSystemDefaultDevice();

        require(device!=nil,@"Metal device");

        printf("GPU: %s\n",device.name.UTF8String);

        N40BufferEngine *engine=[
            [N40BufferEngine alloc]
            initWithDevice:device
        ];

        const NSUInteger bytesA=4545920;
        const NSUInteger bytesB=25165824;

        N40Allocation *a=[
            engine acquire:@"resource-A"
            bytes:bytesA
        ];

        N40Allocation *b=[
            engine acquire:@"resource-B"
            bytes:bytesB
        ];

        require(a!=nil && b!=nil,
            @"RGBA32Uint buffer views");

        N40Allocation *alias=[
            engine acquire:@"resource-B"
            bytes:bytesB
        ];

        require(alias==b,@"Alias identity");

        require(alias.view==b.view,
            @"Alias texture identity");

        require(alias.buffer==b.buffer,
            @"Alias backing memory");

        require(a.buffer!=b.buffer,
            @"Distinct resources");

        printf("TYPED BUFFER A: %lu bytes\n",
            (unsigned long)a.length);

        printf("TYPED BUFFER B: %lu bytes\n",
            (unsigned long)b.length);

        printf("ALIAS STORAGE: PASS\n");

        N40Descriptor descriptors[3]={
            [engine descriptor:a],
            [engine descriptor:b],
            [engine descriptor:alias]
        };

        require(
            memcmp(&descriptors[1],
                   &descriptors[2],
                   sizeof(N40Descriptor))==0,
            @"Descriptor alias"
        );

        printf("TYPED DESCRIPTOR ABI: %zu bytes\n",
            sizeof(N40Descriptor));

        uint32_t *pa=a.buffer.contents;
        uint32_t *pb=b.buffer.contents;

        require(pa && pb,@"Shared UMA mapping");

        for(NSUInteger i=0;i<bytesA/4;i++)
            pa[i]=(uint32_t)i*2654435761u;

        memset(pb,0,bytesB);

        NSError *error=nil;

        id<MTLLibrary> library=[
            device newLibraryWithURL:
            [NSURL fileURLWithPath:
                [NSString stringWithUTF8String:argv[1]]]
            error:&error
        ];

        require(library!=nil,
            error.description ?: @"Library");

        id<MTLFunction> fn=[
            library newFunctionWithName:@"transform"
        ];

        require(fn!=nil,@"Function");

        id<MTLComputePipelineState> pipeline=[
            device newComputePipelineStateWithFunction:fn
            error:&error
        ];

        require(pipeline!=nil,
            error.description ?: @"Pipeline");

        id<MTLCommandQueue> queue=[
            device newCommandQueue
        ];

        require(queue!=nil,@"Queue");

        const uint32_t jobs=70;

        double start=NSProcessInfo.processInfo.systemUptime;

        id<MTLCommandBuffer> command=[
            queue commandBuffer
        ];

        require(command!=nil,@"Command buffer");

        for(uint32_t j=0;j<jobs;j++) {

            N40Allocation *cachedA=[
                engine acquire:@"resource-A"
                bytes:bytesA
            ];

            N40Allocation *cachedB=[
                engine acquire:@"resource-B"
                bytes:bytesB
            ];

            require(cachedA==a && cachedB==b,
                @"Persistent allocation");

            id<MTLComputeCommandEncoder> encoder=[
                command computeCommandEncoder
            ];

            require(encoder!=nil,@"Encoder");

            uint32_t params[2]={
                j*512u,
                0x5a5a0000u+j
            };

            [encoder setComputePipelineState:pipeline];

            [encoder setTexture:cachedA.view
                atIndex:0];

            [encoder setTexture:
                (j%2 ? alias.view : cachedB.view)
                atIndex:1];

            [encoder setBytes:params
                length:sizeof(params)
                atIndex:0];

            [encoder dispatchThreads:MTLSizeMake(512,1,1)
                threadsPerThreadgroup:MTLSizeMake(64,1,1)];

            [encoder endEncoding];
        }

        [command commit];
        [command waitUntilCompleted];

        double wall=(
            NSProcessInfo.processInfo.systemUptime-start
        )*1000.0;

        require(
            command.status==MTLCommandBufferStatusCompleted,
            command.error.description ?: @"GPU completion"
        );

        NSUInteger written=jobs*512u*4u;

        for(NSUInteger i=0;i<bytesB/4;i++) {

            uint32_t expected=0;

            if(i<written) {

                uint32_t job=(uint32_t)(i/4/512);

                expected=
                    ((uint32_t)i*2654435761u) ^
                    (0x5a5a0000u+job);
            }

            require(pb[i]==expected,
                [NSString stringWithFormat:
                    @"Output mismatch at %lu",
                    (unsigned long)i]);
        }

        for(NSUInteger i=0;i<bytesA/4;i++) {

            require(
                pa[i]==(uint32_t)i*2654435761u,
                @"Input buffer modified"
            );
        }

        printf("GPU DISPATCHES: %u\n",jobs);

        printf("COMMAND BUFFERS: 1\n");

        printf("OUTPUT VALUES VERIFIED: %lu\n",
            (unsigned long)(bytesB/4));

        printf("INPUT VALUES VERIFIED: %lu\n",
            (unsigned long)(bytesA/4));

        printf("ALLOCATIONS CREATED: %lu\n",
            (unsigned long)engine.created);

        printf("ALLOCATIONS REUSED: %lu\n",
            (unsigned long)engine.reused);

        printf("ALIAS WRITEBACK: PASS\n");

        printf("OUTSIDE OUTPUT RANGE: PRESERVED\n");

        printf("GPU TIME: %.4f ms\n",
            (command.GPUEndTime-command.GPUStartTime)*1000);

        printf("TOTAL TIME: %.4f ms\n",wall);

        printf("PERSISTENT BUFFER ENGINE: PASS\n");

        return 0;
    }
}
