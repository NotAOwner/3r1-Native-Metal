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

    require(argc == 3, @"Bridge arguments");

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
            "device uint *data [[buffer(0)]],"
            "uint i [[thread_position_in_grid]]) {"
            "data[i] ^= 0xA5A55A5Au;"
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


        uint32_t *header = (uint32_t *)base;

        for (uint32_t round = 1; round <= 24; round++) {

            @autoreleasepool {

                wait_state(state, round * 2);

                double begin =
                    NSProcessInfo.processInfo.systemUptime;

                uint32_t jobs = header[1];

                require(
                    jobs >= 1 && jobs <= 256,
                    @"Invalid command count"
                );

                uint64_t previousEnd = 0;

                // Validate all regions before encoding.
                for (uint32_t j = 0; j < jobs; j++) {
                    uint64_t offset = header[2 + j * 2];
                    uint64_t words = header[3 + j * 2];

                    require(words > 0, @"Empty region");

                    require(
                        offset % 64 == 0,
                        @"Unaligned region"
                    );

                    require(
                        offset >= previousEnd &&
                        offset + words <= WORDS,
                        @"Overlapping or invalid region"
                    );

                    previousEnd = offset + words;
                }

                id<MTLCommandBuffer> command =
                    [queue commandBuffer];

                require(command != nil, @"Command buffer");

                id<MTLComputeCommandEncoder> encoder =
                    [command computeCommandEncoder];

                require(encoder != nil, @"Encoder");

                [encoder setComputePipelineState:pipeline];

                NSUInteger width = MIN(
                    256,
                    pipeline.maxTotalThreadsPerThreadgroup
                );

                for (uint32_t j = 0; j < jobs; j++) {

                    NSUInteger offset =
                        (NSUInteger)header[2 + j * 2] * 4;

                    NSUInteger words =
                        header[3 + j * 2];

                    [encoder setBuffer:buffer
                                offset:offset
                               atIndex:0];

                    [encoder
                        dispatchThreads:MTLSizeMake(words, 1, 1)
                        threadsPerThreadgroup:
                            MTLSizeMake(width, 1, 1)];
                }

                [encoder endEncoding];

                [command commit];
                [command waitUntilCompleted];

                require(
                    command.status ==
                        MTLCommandBufferStatusCompleted,
                    command.error.localizedDescription
                        ?: @"GPU command completion"
                );

                double elapsed =
                    NSProcessInfo.processInfo.systemUptime
                    - begin;

                double gpu =
                    command.GPUEndTime - command.GPUStartTime;

                printf(
                    "NATIVE BATCH %u | JOBS %u | "
                    "ENCODE_SUBMIT %.3f ms | GPU %.3f ms\n",
                    round, jobs, elapsed * 1000,
                    gpu * 1000
                );

                atomic_store_explicit(
                    state,
                    round * 2 + 1,
                    memory_order_release
                );
            }
        }

        wait_state(state, 50);

        printf("NATIVE COMMAND BRIDGE: 24/24 PASS\n");
    }

    munmap(base, TOTAL);

    return 0;
}
