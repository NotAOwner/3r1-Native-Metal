#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static void require(BOOL condition, NSString *message) {
    if (!condition) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

int main(void) {
    const size_t length = 64ULL * 1024 * 1024;
    const size_t count = length / sizeof(uint32_t);

    void *memory = mmap(
        NULL,
        length,
        PROT_READ | PROT_WRITE,
        MAP_PRIVATE | MAP_ANON,
        -1,
        0
    );

    require(memory != MAP_FAILED, @"Memory allocation");

    mach_vm_address_t alias = 0;

    vm_prot_t current = VM_PROT_NONE;
    vm_prot_t maximum = VM_PROT_NONE;

    kern_return_t result = mach_vm_remap(
        mach_task_self(),
        &alias,
        length,
        0,
        VM_FLAGS_ANYWHERE,
        mach_task_self(),
        (mach_vm_address_t)(uintptr_t)memory,
        FALSE,
        &current,
        &maximum,
        VM_INHERIT_NONE
    );

    require(result == KERN_SUCCESS, @"Mach shared alias");

    uint32_t *cpu = memory;
    uint32_t *mirror = (uint32_t *)(uintptr_t)alias;

    require(cpu != mirror, @"Distinct virtual addresses");

    @autoreleasepool {

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        require(device != nil, @"Native Metal device");

        require(
            device.hasUnifiedMemory,
            @"Unified memory support"
        );

        printf("GPU: %s\n", device.name.UTF8String);
        printf("UMA: YES\n");
        printf("PAGE SIZE: %d bytes\n", getpagesize());

        printf(
            "SYSTEM RAM: %.2f GiB\n",
            (double)[NSProcessInfo processInfo].physicalMemory
            / 1073741824.0
        );

        printf(
            "RECOMMENDED GPU WORKING SET: %.2f GiB\n",
            (double)device.recommendedMaxWorkingSetSize
            / 1073741824.0
        );

        printf(
            "CPU ADDRESS: %p\n",
            (void *)cpu
        );

        printf(
            "ALIAS ADDRESS: %p\n",
            (void *)mirror
        );

        id<MTLBuffer> buffer = [
            device newBufferWithBytesNoCopy:memory
            length:length
            options:MTLResourceStorageModeShared
            deallocator:nil
        ];

        require(buffer != nil, @"Metal no-copy buffer");

        require(
            buffer.contents == memory,
            @"Metal buffer shares CPU address"
        );

        printf("METAL NO-COPY BUFFER: PASS\n");
        printf("BUFFER SIZE: 64 MiB\n");

        NSString *shader = @
            "#include <metal_stdlib>\n"
            "using namespace metal;\n"
            "kernel void uma_transform("
            "device uint *data [[buffer(0)]], "
            "uint i [[thread_position_in_grid]]) {"
            "data[i] = data[i] ^ 0xA5A55A5Au;"
            "}\n";

        NSError *error = nil;

        id<MTLLibrary> library = [
            device newLibraryWithSource:shader
            options:nil
            error:&error
        ];

        require(
            library != nil,
            error.localizedDescription ?: @"Shader library"
        );

        id<MTLFunction> function = [
            library newFunctionWithName:@"uma_transform"
        ];

        require(function != nil, @"Compute function");

        id<MTLComputePipelineState> pipeline = [
            device newComputePipelineStateWithFunction:function
            error:&error
        ];

        require(
            pipeline != nil,
            error.localizedDescription ?: @"Compute pipeline"
        );

        id<MTLCommandQueue> queue =
            [device newCommandQueue];

        require(queue != nil, @"Command queue");

        for (uint32_t round = 1; round <= 8; round++) {

            @autoreleasepool {

                uint32_t *writer =
                    (round & 1) ? cpu : mirror;

                uint32_t *reader =
                    (round & 1) ? mirror : cpu;

                for (size_t i = 0; i < count; i++) {
                    writer[i] =
                        (uint32_t)i ^ (round * 1234567u);
                }

                require(
                    reader[count - 1] == writer[count - 1],
                    @"CPU alias coherence"
                );

                id<MTLCommandBuffer> command =
                    [queue commandBuffer];

                require(command != nil, @"Command buffer");

                id<MTLComputeCommandEncoder> encoder =
                    [command computeCommandEncoder];

                require(encoder != nil, @"Compute encoder");

                [encoder setComputePipelineState:pipeline];

                [encoder setBuffer:buffer
                            offset:0
                           atIndex:0];

                NSUInteger width =
                    MIN(256, pipeline.maxTotalThreadsPerThreadgroup);

                [encoder
                    dispatchThreads:MTLSizeMake(count, 1, 1)
                    threadsPerThreadgroup:MTLSizeMake(width, 1, 1)];

                [encoder endEncoding];

                double begin =
                    NSProcessInfo.processInfo.systemUptime;

                [command commit];
                [command waitUntilCompleted];

                double elapsed =
                    NSProcessInfo.processInfo.systemUptime - begin;

                require(
                    command.status == MTLCommandBufferStatusCompleted,
                    command.error.localizedDescription
                        ?: @"GPU completion"
                );

                for (size_t i = 0; i < count; i++) {
                    uint32_t expected =
                        ((uint32_t)i ^ (round * 1234567u))
                        ^ 0xA5A55A5Au;

                    if (cpu[i] != expected ||
                        mirror[i] != expected) {

                        fprintf(
                            stderr,
                            "FAIL round=%u index=%zu\n",
                            round,
                            i
                        );

                        exit(2);
                    }
                }

                printf(
                    "ROUND %u: PASS | CPU/GPU %.3f ms",
                    round,
                    elapsed * 1000.0
                );

                double gpu =
                    command.GPUEndTime - command.GPUStartTime;

                if (command.GPUStartTime > 0 && gpu > 0) {
                    printf(" | GPU %.3f ms", gpu * 1000.0);
                }

                printf("\n");
                fflush(stdout);
            }
        }

        printf(
            "METAL DEVICE ALLOCATION: %.2f MiB\n",
            (double)device.currentAllocatedSize / 1048576.0
        );

        printf("COHERENCE TESTS: 8/8 PASS\n");
        printf("CPU TO GPU: PASS\n");
        printf("GPU TO CPU: PASS\n");
        printf("SHARED VIRTUAL ALIAS: PASS\n");
        printf("EXPLICIT BUFFER COPIES: NONE\n");
    }

    mach_vm_deallocate(
        mach_task_self(),
        alias,
        length
    );

    munmap(memory, length);

    printf("===== NATIVE UMA VALIDATED =====\n");

    return 0;
}
