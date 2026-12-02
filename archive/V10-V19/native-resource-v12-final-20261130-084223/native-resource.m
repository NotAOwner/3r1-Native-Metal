#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    uint64_t address;
    uint64_t resourceID;
    uint64_t metadata;
} Descriptor;

_Static_assert(sizeof(Descriptor) == 24, "Descriptor ABI");

typedef struct {
    uint32_t sourceIndex;
    uint32_t destinationIndex;
    uint32_t elementCount;
    uint32_t seed;
} Parameters;

enum {
    ELEMENTS = 4096,
    GUARD = 64,
    HEAP_ENTRIES = 16,
    ROUNDS = 32
};

static void require(BOOL ok, NSString *message) {
    if (!ok) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

static Descriptor describe(
    id<MTLBuffer> buffer,
    NSUInteger offset,
    NSUInteger size
) {
    require(buffer != nil, @"Missing resource");

    require(
        offset <= buffer.length &&
        size <= buffer.length - offset &&
        size > 0 &&
        size <= UINT32_MAX &&
        offset % 16 == 0,
        @"Invalid resource range"
    );

    Descriptor d = {
        buffer.gpuAddress + offset,
        0,
        size
    };

    require(d.address != 0, @"Invalid GPU address");

    return d;
}

int main(int argc, char **argv) {

    setbuf(stdout, NULL);

    @autoreleasepool {

        require(argc == 2, @"Library path");

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        require(device != nil, @"Metal device");
        require(device.hasUnifiedMemory, @"UMA");

        require(
            device.argumentBuffersSupport ==
                MTLArgumentBuffersTier2,
            @"Argument buffers Tier 2"
        );

        printf("GPU: %s\n", device.name.UTF8String);
        printf("UMA: PASS\n");
        printf("ARGUMENT BUFFER TIER 2: PASS\n");

        NSError *error = nil;

        NSString *path =
            [NSString stringWithUTF8String:argv[1]];

        id<MTLLibrary> library = [
            device newLibraryWithURL:
                [NSURL fileURLWithPath:path]
            error:&error
        ];

        require(
            library != nil,
            error.localizedDescription ?: @"Library"
        );

        id<MTLFunction> function =
            [library newFunctionWithName:@"main"];

        require(function != nil, @"Shader entry");

        id<MTLComputePipelineState> pipeline = [
            device newComputePipelineStateWithFunction:function
            error:&error
        ];

        require(
            pipeline != nil,
            error.localizedDescription ?: @"Pipeline"
        );

        require(
            pipeline.maxTotalThreadsPerThreadgroup >= 64,
            @"Threadgroup limit"
        );

        id<MTLCommandQueue> queue =
            [device newCommandQueue];

        require(queue != nil, @"Command queue");

        const NSUInteger bytes = ELEMENTS * 4;
        const NSUInteger guardBytes = GUARD * 4;
        const NSUInteger allocation = bytes + 2 * guardBytes;

        id<MTLBuffer> source = [
            device newBufferWithLength:allocation
            options:MTLResourceStorageModeShared
        ];

        id<MTLBuffer> destination = [
            device newBufferWithLength:allocation
            options:MTLResourceStorageModeShared
        ];

        id<MTLBuffer> constants = [
            device newBufferWithLength:256
            options:MTLResourceStorageModeShared
        ];

        id<MTLBuffer> heap = [
            device newBufferWithLength:
                HEAP_ENTRIES * sizeof(Descriptor)
            options:MTLResourceStorageModeShared
        ];

        id<MTLBuffer> arguments = [
            device newBufferWithLength:256
            options:MTLResourceStorageModeShared
        ];

        require(
            source && destination && constants &&
            heap && arguments,
            @"Resource allocation"
        );

        printf("NATIVE ALLOCATIONS: PASS\n");

        uint32_t *src = source.contents;
        uint32_t *dst = destination.contents;

        const uint32_t sentinel = 0xDEADBEEFu;

        for (uint32_t round = 1; round <= ROUNDS; round++) {

            @autoreleasepool {

                uint32_t si = (round & 1) ? 3 : 9;
                uint32_t di = (round & 1) ? 7 : 2;

                uint32_t seed =
                    0xA5A55A5Au ^ (round * 1234567u);

                for (NSUInteger i = 0;
                     i < ELEMENTS + 2 * GUARD;
                     i++) {

                    src[i] = sentinel;
                    dst[i] = sentinel;
                }

                for (uint32_t i = 0; i < ELEMENTS; i++) {
                    src[GUARD+i] =
                        (i * 2654435761u) ^ round;
                }

                Parameters p = {
                    si, di, ELEMENTS, seed
                };

                memset(constants.contents, 0, constants.length);

                memcpy(
                    constants.contents,
                    &p,
                    sizeof(p)
                );

                memset(heap.contents, 0, heap.length);
                memset(arguments.contents, 0, arguments.length);

                Descriptor *table = heap.contents;
                Descriptor *top = arguments.contents;

                table[si] = describe(
                    source, guardBytes, bytes
                );

                table[di] = describe(
                    destination, guardBytes, bytes
                );

                top[0] = describe(
                    constants, 0, constants.length
                );

                double start =
                    NSProcessInfo.processInfo.systemUptime;

                id<MTLCommandBuffer> cmd =
                    [queue commandBuffer];

                require(cmd != nil, @"Command buffer");

                id<MTLComputeCommandEncoder> encoder =
                    [cmd computeCommandEncoder];

                require(encoder != nil, @"Encoder");

                [encoder setComputePipelineState:pipeline];

                [encoder setBuffer:heap
                            offset:0
                           atIndex:0];

                [encoder setBuffer:arguments
                            offset:0
                           atIndex:2];

                [encoder useResource:source
                               usage:MTLResourceUsageRead];

                [encoder useResource:constants
                               usage:MTLResourceUsageRead];

                [encoder useResource:destination
                               usage:(MTLResourceUsageRead |
                                      MTLResourceUsageWrite)];

                [encoder
                    dispatchThreadgroups:
                        MTLSizeMake(ELEMENTS/64,1,1)
                    threadsPerThreadgroup:
                        MTLSizeMake(64,1,1)];

                [encoder endEncoding];

                [cmd commit];
                [cmd waitUntilCompleted];

                double elapsed =
                    NSProcessInfo.processInfo.systemUptime
                    - start;

                require(
                    cmd.status ==
                        MTLCommandBufferStatusCompleted,
                    cmd.error.localizedDescription
                        ?: @"GPU execution failed"
                );

                for (uint32_t i = 0; i < ELEMENTS; i++) {

                    uint32_t original =
                        (i * 2654435761u) ^ round;

                    uint32_t expected =
                        (original ^ seed) + i;

                    if (dst[GUARD+i] != expected) {

                        fprintf(stderr,
                            "MISMATCH: ROUND=%u WORD=%u "
                            "EXPECTED=%08x ACTUAL=%08x\n",
                            round, i, expected, dst[GUARD+i]);

                        return 2;
                    }

                    require(
                        src[GUARD+i] == original,
                        @"Source modified"
                    );
                }

                for (uint32_t i = 0; i < GUARD; i++) {

                    require(
                        src[i] == sentinel &&
                        dst[i] == sentinel &&
                        src[GUARD+ELEMENTS+i] == sentinel &&
                        dst[GUARD+ELEMENTS+i] == sentinel,
                        @"Guard corruption"
                    );
                }

                double gpu =
                    cmd.GPUEndTime - cmd.GPUStartTime;

                printf(
                    "ROUND %02u | SRV %u | UAV %u | "
                    "TOTAL %.3f ms | GPU %.3f ms | "
                    "DATA PASS | GUARDS PASS\n",
                    round, si, di,
                    elapsed * 1000,
                    gpu * 1000
                );
            }
        }

        printf("DYNAMIC RESOURCE HEAP: PASS\n");
        printf("TOP LEVEL ARGUMENT BUFFER: PASS\n");
        printf("GPU ADDRESS OFFSET: PASS\n");
        printf("SRV / UAV / CBV: PASS\n");
        printf("GUARD REGIONS: PASS\n");
        printf("BINDLESS EXECUTION: 32/32 PASS\n");

        printf(
            "VERIFIED OUTPUT WORDS: %u\n",
            ROUNDS * ELEMENTS
        );

        return 0;
    }
}
