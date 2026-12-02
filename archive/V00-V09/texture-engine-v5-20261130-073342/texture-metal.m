#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void require(BOOL ok, NSString *message) {
    if (!ok) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

static int compare_double(const void *a, const void *b) {
    double x = *(const double *)a;
    double y = *(const double *)b;
    return (x > y) - (x < y);
}

static double median(double *a) {
    qsort(a, 10, sizeof(double), compare_double);
    return (a[4] + a[5]) / 2;
}

int main(int argc, char **argv) {

    require(argc == 2, @"Fixture directory required");

    @autoreleasepool {

        id<MTLDevice> device = MTLCreateSystemDefaultDevice();

        require(device != nil, @"Metal device");
        require(device.hasUnifiedMemory, @"UMA required");

        printf("GPU: %s\n", device.name.UTF8String);

        NSString *shader = @
            "#include <metal_stdlib>\n"
            "using namespace metal;\n"
            "kernel void detile("
            "device const uint *src [[buffer(0)]],"
            "device uint *dst [[buffer(1)]],"
            "device const uint *xs [[buffer(2)]],"
            "device const uint *ys [[buffer(3)]],"
            "constant uint &width [[buffer(4)]],"
            "constant uint &words [[buffer(5)]],"
            "uint2 p [[thread_position_in_grid]]) {"
            "uint from = xs[p.x] + ys[p.y];"
            "uint to = (p.y * width + p.x) * words;"
            "for(uint k=0;k<words;k++)"
            "dst[to+k] = src[from+k];"
            "}\n";

        NSError *error = nil;

        id<MTLLibrary> library = [
            device newLibraryWithSource:shader
            options:nil error:&error
        ];

        require(
            library != nil,
            error.localizedDescription ?: @"Shader build"
        );

        id<MTLFunction> function = [
            library newFunctionWithName:@"detile"
        ];

        require(function != nil, @"Kernel");

        id<MTLComputePipelineState> pipeline = [
            device newComputePipelineStateWithFunction:function
            error:&error
        ];

        require(
            pipeline != nil,
            error.localizedDescription ?: @"Pipeline"
        );

        id<MTLCommandQueue> queue = [device newCommandQueue];

        require(queue != nil, @"Queue");

        NSString *root = [
            NSString stringWithUTF8String:argv[1]
        ];

        for (NSString *name in @[@"rgba8", @"bc7"]) {

            NSString *folder = [
                root stringByAppendingPathComponent:name
            ];

            NSString *meta = [
                NSString stringWithContentsOfFile:
                    [folder stringByAppendingPathComponent:
                        @"metadata.txt"]
                encoding:NSUTF8StringEncoding
                error:&error
            ];

            require(meta != nil, @"Metadata");

            unsigned width, height, bpe;

            require(
                sscanf(meta.UTF8String, "%u %u %u",
                       &width, &height, &bpe) == 3,
                @"Metadata format"
            );

            require(
                bpe == 4 || bpe == 16,
                @"Supported element size"
            );

            NSString *path = [
                folder stringByAppendingPathComponent:@"source.bin"
            ];

            int fd = open(path.fileSystemRepresentation, O_RDONLY);

            require(fd >= 0, @"Open source");

            struct stat st;

            require(fstat(fd, &st) == 0, @"Source size");

            size_t length = (size_t)st.st_size;

            size_t page = (size_t)getpagesize();

            require(length % page == 0, @"Page-aligned length");

            void *memory = mmap(
                NULL, length, PROT_READ,
                MAP_PRIVATE, fd, 0
            );

            close(fd);

            require(memory != MAP_FAILED, @"Source mapping");

            @autoreleasepool {

                NSData *reference = [
                    NSData dataWithContentsOfFile:
                        [folder stringByAppendingPathComponent:
                            @"reference.bin"]
                ];

                NSData *xs = [
                    NSData dataWithContentsOfFile:
                        [folder stringByAppendingPathComponent:
                            @"x.bin"]
                ];

                NSData *ys = [
                    NSData dataWithContentsOfFile:
                        [folder stringByAppendingPathComponent:
                            @"y.bin"]
                ];

                size_t outputSize =
                    (size_t)width * height * bpe;

                require(
                    reference.length == outputSize &&
                    xs.length == (size_t)width * 4 &&
                    ys.length == (size_t)height * 4,
                    @"Fixture lengths"
                );

                id<MTLBuffer> input = [
                    device newBufferWithBytesNoCopy:memory
                    length:length
                    options:MTLResourceStorageModeShared
                    deallocator:nil
                ];

                require(input != nil, @"No-copy input");

                id<MTLBuffer> output = [
                    device newBufferWithLength:outputSize
                    options:MTLResourceStorageModeShared
                ];

                id<MTLBuffer> bx = [
                    device newBufferWithBytes:xs.bytes
                    length:xs.length
                    options:MTLResourceStorageModeShared
                ];

                id<MTLBuffer> by = [
                    device newBufferWithBytes:ys.bytes
                    length:ys.length
                    options:MTLResourceStorageModeShared
                ];

                require(output && bx && by, @"Metal buffers");

                uint32_t words = bpe / 4;

                double wall[10], gpu[10];

                for (int round = 0; round < 12; round++) {

                    @autoreleasepool {

                        double start =
                            NSProcessInfo.processInfo.systemUptime;

                        id<MTLCommandBuffer> command =
                            [queue commandBuffer];

                        require(command != nil, @"Command buffer");

                        id<MTLComputeCommandEncoder> encoder =
                            [command computeCommandEncoder];

                        require(encoder != nil, @"Compute encoder");

                        [encoder setComputePipelineState:pipeline];

                        [encoder setBuffer:input offset:0 atIndex:0];
                        [encoder setBuffer:output offset:0 atIndex:1];
                        [encoder setBuffer:bx offset:0 atIndex:2];
                        [encoder setBuffer:by offset:0 atIndex:3];

                        [encoder setBytes:&width
                                   length:sizeof(width)
                                  atIndex:4];

                        [encoder setBytes:&words
                                   length:sizeof(words)
                                  atIndex:5];

                        NSUInteger tx = pipeline.threadExecutionWidth;

                        NSUInteger ty = MIN(
                            8,
                            pipeline.maxTotalThreadsPerThreadgroup / tx
                        );

                        [encoder
                            dispatchThreads:MTLSizeMake(width,height,1)
                            threadsPerThreadgroup:MTLSizeMake(tx,ty,1)];

                        [encoder endEncoding];

                        [command commit];
                        [command waitUntilCompleted];

                        double elapsed =
                            NSProcessInfo.processInfo.systemUptime - start;

                        require(
                            command.status ==
                                MTLCommandBufferStatusCompleted,
                            command.error.localizedDescription
                                ?: @"GPU completion"
                        );

                        require(
                            memcmp(
                                output.contents,
                                reference.bytes,
                                outputSize
                            ) == 0,
                            @"Texture data mismatch"
                        );

                        double duration =
                            command.GPUEndTime - command.GPUStartTime;

                        require(duration > 0, @"GPU timing");

                        if (round >= 2) {
                            wall[round-2] = elapsed * 1000;
                            gpu[round-2] = duration * 1000;
                        }
                    }
                }

                printf(
                    "METAL RESULT | %s | "
                    "TOTAL %.3f ms | GPU %.3f ms | 12/12 PASS\n",
                    name.UTF8String,
                    median(wall), median(gpu)
                );

                input = nil;
                output = nil;
            }

            munmap(memory, length);
        }

        printf("NATIVE TEXTURE GPU VALIDATION: PASS\n");
    }

    return 0;
}
