#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>

#define HEADER (64ULL * 1024)
#define PAYLOAD (64ULL * 1024 * 1024)
#define TOTAL (HEADER + PAYLOAD)
#define WORDS (PAYLOAD / sizeof(uint32_t))

static void require(BOOL condition, NSString *message) {
    if (!condition) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

static void wait_state(
    _Atomic uint32_t *state,
    uint32_t expected
) {
    double start = NSProcessInfo.processInfo.systemUptime;

    while (
        atomic_load_explicit(
            state, memory_order_acquire
        ) != expected
    ) {
        require(
            NSProcessInfo.processInfo.systemUptime
                - start < 90.0,
            @"Bridge synchronization timeout"
        );

        usleep(1000);
    }
}

int main(int argc, char **argv) {

    setbuf(stdout, NULL);

    require(argc == 4, @"Bridge arguments");

    int fd = open(argv[1], O_RDWR);
    require(fd >= 0, @"Open shared region");

    void *base = mmap(
        NULL, TOTAL,
        PROT_READ | PROT_WRITE,
        MAP_SHARED, fd, 0
    );

    close(fd);

    require(base != MAP_FAILED, @"Shared mapping");

    _Atomic uint32_t *state = base;

    uint32_t *data =
        (uint32_t *)((uint8_t *)base + HEADER);

    require(
        atomic_is_lock_free(state),
        @"Lock-free atomic synchronization"
    );

    @autoreleasepool {

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        require(device != nil, @"Metal device");
        require(device.hasUnifiedMemory, @"UMA");

        printf("NATIVE GPU: %s\n", device.name.UTF8String);

        id<MTLBuffer> buffer = [
            device newBufferWithBytesNoCopy:data
            length:PAYLOAD
            options:MTLResourceStorageModeShared
            deallocator:nil
        ];

        require(
            buffer != nil,
            @"Metal file-backed no-copy buffer"
        );

        require(
            buffer.contents == data,
            @"Metal mapping identity"
        );

        printf("FILE-BACKED METAL BUFFER: PASS\n");
        printf("NATIVE PAYLOAD ADDRESS: %p\n", data);


        NSString *shader = @
            "#include <metal_stdlib>\n"
            "using namespace metal;\n"
            "kernel void bridge("
            "device const uint *src [[buffer(0)]],"
            "device uint *dst [[buffer(1)]],"
            "device const uint *xs [[buffer(2)]],"
            "device const uint *ys [[buffer(3)]],"
            "constant uint &width [[buffer(4)]],"
            "constant uint &words [[buffer(5)]],"
            "uint2 p [[thread_position_in_grid]]) {"
            "uint from=xs[p.x]+ys[p.y];"
            "uint to=(p.y*width+p.x)*words;"
            "for(uint k=0;k<words;k++)"
            "dst[to+k]=src[from+k];"
            "}\n";

        NSError *error = nil;

        id<MTLLibrary> library = [
            device newLibraryWithSource:shader
            options:nil error:&error
        ];

        require(
            library != nil,
            error.localizedDescription ?: @"Library"
        );

        id<MTLFunction> function = [
            library newFunctionWithName:@"bridge"
        ];

        require(function != nil, @"Function");

        id<MTLComputePipelineState> pipeline = [
            device newComputePipelineStateWithFunction:function
            error:&error
        ];

        require(
            pipeline != nil,
            error.localizedDescription ?: @"Pipeline"
        );

        id<MTLCommandQueue> queue =
            [device newCommandQueue];

        require(queue != nil, @"Command queue");


        const NSUInteger S = 16 * 1024 * 1024;

        uint32_t widths[2] = {2048, 1024};
        uint32_t words[2] = {1, 4};

        NSMutableArray *bx = [NSMutableArray array];
        NSMutableArray *by = [NSMutableArray array];

        NSString *root = [
            NSString stringWithUTF8String:argv[3]
        ];

        for (NSString *name in @[@"rgba8", @"bc7"]) {

            NSString *folder = [
                root stringByAppendingPathComponent:name
            ];

            NSData *x = [
                NSData dataWithContentsOfFile:
                    [folder stringByAppendingPathComponent:@"x.bin"]
            ];

            NSData *y = [
                NSData dataWithContentsOfFile:
                    [folder stringByAppendingPathComponent:@"y.bin"]
            ];

            require(x && y, @"Address tables");

            NSUInteger n = bx.count;

            require(
                x.length == widths[n] * 4 &&
                y.length == widths[n] * 4,
                @"Address table sizes"
            );

            id<MTLBuffer> xb = [
                device newBufferWithBytes:x.bytes
                length:x.length
                options:MTLResourceStorageModeShared
            ];

            id<MTLBuffer> yb = [
                device newBufferWithBytes:y.bytes
                length:y.length
                options:MTLResourceStorageModeShared
            ];

            require(xb && yb, @"Address buffers");

            [bx addObject:xb];
            [by addObject:yb];
        }

        atomic_store_explicit(
            state, 1, memory_order_release
        );

        int ready = open(
            argv[2],
            O_CREAT | O_EXCL | O_WRONLY,
            0600
        );

        require(ready >= 0, @"Ready marker");
        close(ready);


        for (uint32_t round = 1; round <= 12; round++) {

            @autoreleasepool {

                wait_state(state, round * 2);

                double t =
                    NSProcessInfo.processInfo.systemUptime;

                id<MTLCommandBuffer> command =
                    [queue commandBuffer];

                require(command != nil, @"Command buffer");

                id<MTLComputeCommandEncoder> encoder =
                    [command computeCommandEncoder];

                require(encoder != nil, @"Encoder");

                [encoder setComputePipelineState:pipeline];

                NSUInteger tx = pipeline.threadExecutionWidth;

                NSUInteger ty = MIN(
                    8,
                    pipeline.maxTotalThreadsPerThreadgroup / tx
                );

                for (NSUInteger j = 0; j < 2; j++) {

                    [encoder setBuffer:buffer
                                offset:j*S
                               atIndex:0];

                    [encoder setBuffer:buffer
                                offset:(j+2)*S
                               atIndex:1];

                    [encoder setBuffer:bx[j] offset:0 atIndex:2];
                    [encoder setBuffer:by[j] offset:0 atIndex:3];

                    [encoder setBytes:&widths[j]
                               length:4 atIndex:4];

                    [encoder setBytes:&words[j]
                               length:4 atIndex:5];

                    [encoder
                        dispatchThreads:
                            MTLSizeMake(widths[j],widths[j],1)
                        threadsPerThreadgroup:
                            MTLSizeMake(tx,ty,1)];
                }

                [encoder endEncoding];

                [command commit];
                [command waitUntilCompleted];

                require(
                    command.status ==
                        MTLCommandBufferStatusCompleted,
                    command.error.localizedDescription
                        ?: @"GPU completion"
                );

                printf(
                    "METAL BATCH %u | TOTAL %.3f ms | GPU %.3f ms\n",
                    round,
                    (NSProcessInfo.processInfo.systemUptime-t)*1000,
                    (command.GPUEndTime-command.GPUStartTime)*1000
                );

                atomic_store_explicit(
                    state, round*2+1, memory_order_release
                );
            }
        }

        wait_state(state, 26);

        printf("NATIVE TEXTURE BRIDGE: 12/12 PASS\n");
    }

    munmap(base, TOTAL);

    return 0;
}
