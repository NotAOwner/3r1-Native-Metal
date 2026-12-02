#import "NativeEngine.h"
#include <stdint.h>
#include <stdio.h>

#define CHECK(condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "FAILED: %s\n", #condition); \
        return 1; \
    } \
} while (0)

@interface DeviceProbe : NSObject

- (instancetype)initWithDevice:(id)device;
- (id<MTLDevice>)device;

@end

@implementation DeviceProbe {
    id _device;
}

- (instancetype)initWithDevice:(id)device {
    self = [super init];
    if (self)
        _device = device;
    return self;
}

- (id<MTLDevice>)device {
    return _device;
}

@end

@interface UnavailableQueue : DeviceProbe
@end

@implementation UnavailableQueue

- (id<MTLCommandBuffer>)commandBuffer {
    return nil;
}

@end

static int run_iteration(uint32_t iteration) {
    __weak N31Engine *releasedEngine = nil;
    @autoreleasepool {
        N31Engine *engine = [[N31Engine alloc] init];
        CHECK(engine != nil);
        releasedEngine = engine;

        NSError *error = nil;
        NSString *source =
            @"#include <metal_stdlib>\n"
             "using namespace metal;\n"
             "kernel void contract("
             "device const uint *input [[buffer(0)]],"
             "device uint *output [[buffer(1)]],"
             "uint i [[thread_position_in_grid]]) {"
             " output[i] = input[i] * 4u + 3u; }\n";

        id<MTLLibrary> library = [engine.device newLibraryWithSource:source
                                                               options:nil
                                                                 error:&error];
        CHECK(library != nil);
        id<MTLFunction> function = [library newFunctionWithName:@"contract"];
        CHECK(function != nil);
        id<MTLComputePipelineState> pipeline =
            [engine.device newComputePipelineStateWithFunction:function error:&error];
        CHECK(pipeline != nil);

        const uint32_t count = 256;
        const NSUInteger length = count * sizeof(uint32_t);
        id<MTLBuffer> input = [engine.device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> output = [engine.device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> replacement = [engine.device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        CHECK(input != nil && output != nil && replacement != nil);

        uint32_t *values = input.contents;
        for (uint32_t i = 0; i < count; i++)
            values[i] = i * 5u + iteration + 1u;

        CHECK([engine registerResource:input identifier:10]);
        CHECK([engine registerResource:output identifier:11]);
        CHECK(![engine registerResource:nil identifier:12]);
        CHECK(![engine registerResource:replacement identifier:10]);
        DeviceProbe *foreignResource = [[DeviceProbe alloc] initWithDevice:[NSObject new]];
        CHECK(![engine registerResource:(id<MTLResource>)foreignResource identifier:12]);
        CHECK([engine resource:10] == input);
        CHECK([engine resource:999] == nil);
        CHECK([engine registerPipeline:pipeline identifier:40]);
        CHECK(![engine registerPipeline:nil identifier:41]);
        CHECK(![engine registerPipeline:pipeline identifier:40]);
        DeviceProbe *foreignPipeline = [[DeviceProbe alloc] initWithDevice:[NSObject new]];
        CHECK(![engine registerPipeline:(id<MTLComputePipelineState>)foreignPipeline identifier:41]);
        CHECK([engine pipeline:999] == nil);

        N31Engine *unavailable = [[N31Engine alloc]
            initWithDevice:engine.device
                      queue:(id<MTLCommandQueue>)[[UnavailableQueue alloc] initWithDevice:engine.device]];
        CHECK(unavailable != nil);
        CHECK([unavailable begin] == nil);

        DeviceProbe *foreignQueue = [[DeviceProbe alloc] initWithDevice:[NSObject new]];
        CHECK([[N31Engine alloc] initWithDevice:engine.device
                                        queue:(id<MTLCommandQueue>)foreignQueue] == nil);
        DeviceProbe *foreignCommand = [[DeviceProbe alloc] initWithDevice:[NSObject new]];
        CHECK(![engine encode:(id<MTLCommandBuffer>)foreignCommand pipeline:40
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(1, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);

        id<MTLCommandBuffer> command = [engine begin];
        CHECK(command != nil);
        CHECK(![engine encode:nil pipeline:40
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(1, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);
        CHECK(![engine encode:command pipeline:40
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(1, 1, 1)
                          bind:nil]);
        CHECK(![engine encode:command pipeline:999
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(1, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);
        CHECK(![engine encode:command pipeline:40
                        groups:MTLSizeMake(0, 1, 1)
                       threads:MTLSizeMake(1, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);
        CHECK(![engine encode:command pipeline:40
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(0, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);
        CHECK(![engine encode:command pipeline:40
                        groups:MTLSizeMake(1, 1, 1)
                       threads:MTLSizeMake(pipeline.maxTotalThreadsPerThreadgroup + 1, 1, 1)
                          bind:^(id<MTLComputeCommandEncoder> encoder) {
            (void)encoder;
        }]);

        CHECK([engine encode:command pipeline:40
                       groups:MTLSizeMake(4, 1, 1)
                      threads:MTLSizeMake(64, 1, 1)
                         bind:^(id<MTLComputeCommandEncoder> encoder) {
            [encoder setBuffer:(id<MTLBuffer>)[engine resource:10] offset:0 atIndex:0];
            [encoder setBuffer:(id<MTLBuffer>)[engine resource:11] offset:0 atIndex:1];
        }]);

        [engine submit:command];
        [command waitUntilCompleted];
        CHECK(command.status == MTLCommandBufferStatusCompleted);

        uint32_t exact = 0;
        uint32_t *results = output.contents;
        for (uint32_t i = 0; i < count; i++) {
            if (results[i] == values[i] * 4u + 3u)
                exact++;
        }

        CHECK(exact == count);
    }
    CHECK(releasedEngine == nil);
    return 0;
}

int main(void) {
    const uint32_t iterations = 32;
    uint32_t passed = 0;

    for (uint32_t iteration = 0; iteration < iterations; iteration++) {
        if (run_iteration(iteration) != 0)
            return 1;
        passed++;
    }

    printf("RESOURCE ADMISSION: PASS\n");
    printf("INVALID INPUTS: PASS\n");
    printf("INJECTED DEPENDENCIES: PASS\n");
    printf("ENGINE RELEASE: PASS\n");
    printf("BYTE-EXACT WORDS: 256/256\n");
    printf("ITERATIONS: %u/%u\n", passed, iterations);
    printf("RESOURCE CONTRACT: PASS\n");
    return 0;
}
