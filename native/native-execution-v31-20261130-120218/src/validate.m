#import "NativeEngine.h"
#include <stdio.h>
#include <stdint.h>

#define CHECK(x) do { \
    if (!(x)) { \
        fprintf(stderr, "FAILED: %s\n", #x); \
        return 1; \
    } \
} while (0)

int main(void) {
    @autoreleasepool {

        N31Engine *engine = [[N31Engine alloc] init];

        CHECK(engine != nil);

        printf("GPU: %s\n", engine.device.name.UTF8String);

        printf("UNIFIED MEMORY: %s\n",
               engine.device.hasUnifiedMemory ? "YES" : "NO");

        NSString *source =
            @"#include <metal_stdlib>\n"
             "using namespace metal;\n"
             "kernel void seed("
             "device uint *a [[buffer(0)]],"
             "uint i [[thread_position_in_grid]])"
             "{ a[i] = i * 3u + 7u; }\n"
             "kernel void finish("
             "device const uint *a [[buffer(0)]],"
             "device uint *b [[buffer(1)]],"
             "uint i [[thread_position_in_grid]])"
             "{ b[i] = a[i] * 2u + 1u; }\n";

        NSError *error = nil;

        id<MTLLibrary> library =
            [engine.device newLibraryWithSource:source
                                       options:nil
                                         error:&error];

        if (!library)
            NSLog(@"%@", error);

        CHECK(library != nil);

        id<MTLFunction> f1 =
            [library newFunctionWithName:@"seed"];

        id<MTLFunction> f2 =
            [library newFunctionWithName:@"finish"];

        CHECK(f1 != nil && f2 != nil);

        id<MTLComputePipelineState> p1 =
            [engine.device newComputePipelineStateWithFunction:f1
                                                        error:&error];

        id<MTLComputePipelineState> p2 =
            [engine.device newComputePipelineStateWithFunction:f2
                                                        error:&error];

        CHECK(p1 != nil && p2 != nil);

        CHECK([engine registerPipeline:p1 identifier:1]);
        CHECK([engine registerPipeline:p2 identifier:2]);

        const uint32_t count = 256;

        id<MTLBuffer> persistent =
            [engine.device newBufferWithLength:count*sizeof(uint32_t)
                options:MTLResourceStorageModePrivate |
                        MTLResourceHazardTrackingModeTracked];

        id<MTLBuffer> result =
            [engine.device newBufferWithLength:count*sizeof(uint32_t)
                options:MTLResourceStorageModeShared |
                        MTLResourceHazardTrackingModeTracked];

        CHECK(persistent != nil && result != nil);

        CHECK([engine registerResource:persistent identifier:10]);
        CHECK([engine registerResource:result identifier:11]);

        id<MTLCommandBuffer> first = [engine begin];

        CHECK(first != nil);

        CHECK([engine encode:first
                      pipeline:1
                        groups:MTLSizeMake(4,1,1)
                       threads:MTLSizeMake(64,1,1)
                          bind:^(id<MTLComputeCommandEncoder> e) {

            [e setBuffer:(id<MTLBuffer>)[engine resource:10]
                  offset:0
                 atIndex:0];

        }]);

        [engine submit:first];

        // No CPU wait, readback or resource copy between passes.

        id<MTLCommandBuffer> second = [engine begin];

        CHECK(second != nil);

        CHECK([engine resource:10] == persistent);

        CHECK([engine encode:second
                      pipeline:2
                        groups:MTLSizeMake(4,1,1)
                       threads:MTLSizeMake(64,1,1)
                          bind:^(id<MTLComputeCommandEncoder> e) {

            [e setBuffer:(id<MTLBuffer>)[engine resource:10]
                  offset:0
                 atIndex:0];

            [e setBuffer:(id<MTLBuffer>)[engine resource:11]
                  offset:0
                 atIndex:1];

        }]);

        [engine submit:second];

        // Single final validation wait.

        [second waitUntilCompleted];

        CHECK(first.status == MTLCommandBufferStatusCompleted);
        CHECK(second.status == MTLCommandBufferStatusCompleted);

        uint32_t *values = result.contents;
        uint32_t exact = 0;

        for (uint32_t i = 0; i < count; i++) {
            uint32_t expected = (i*3u + 7u)*2u + 1u;

            if (values[i] == expected)
                exact++;
        }

        printf("NATIVE PIPELINES: 2\n");
        printf("PERSISTENT RESOURCES: 2\n");
        printf("COMMAND BUFFERS: 2\n");
        printf("NATIVE DISPATCHES: 2\n");
        printf("INTERMEDIATE CPU WAITS: 0\n");
        printf("INTERMEDIATE RESOURCE COPIES: 0\n");
        printf("FINAL CPU VALIDATION: 1\n");
        printf("BYTE-EXACT WORDS: %u/%u\n", exact, count);

        CHECK(exact == count);

        printf("PERSISTENT EXECUTION: PASS\n");

        return 0;
    }
}
