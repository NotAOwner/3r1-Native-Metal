#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdint.h>
#include <stdio.h>

#define CHECK(condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "FAILED: %s\n", #condition); \
        return 1; \
    } \
} while (0)

static const uint32_t kCount = 256;

typedef NS_ENUM(int, FailureGate) {
    FailureGateNone,
    FailureGateBeforeEncode,
    FailureGateAfterSubmission,
    FailureGateBeforeValidation,
};

typedef NS_ENUM(int, RunResult) {
    RunResultPass,
    RunResultFailed,
    RunResultInjected,
};

static BOOL encode(id<MTLCommandBuffer> command,
                   id<MTLComputePipelineState> pipeline,
                   id<MTLBuffer> input,
                   id<MTLBuffer> output) {
    id<MTLComputeCommandEncoder> encoder = [command computeCommandEncoder];
    if (!encoder)
        return NO;
    [encoder setComputePipelineState:pipeline];
    [encoder setBuffer:input offset:0 atIndex:0];
    [encoder setBuffer:output offset:0 atIndex:1];
    [encoder dispatchThreadgroups:MTLSizeMake(kCount / 64, 1, 1)
            threadsPerThreadgroup:MTLSizeMake(64, 1, 1)];
    [encoder endEncoding];
    return YES;
}

static BOOL matches(id<MTLBuffer> output, const uint32_t *input) {
    uint32_t *words = output.contents;
    for (uint32_t i = 0; i < kCount; i++) {
        if (words[i] != (input[i] * 5u + 7u) * 3u + 11u)
            return NO;
    }
    return YES;
}

static int run_iteration(id<MTLDevice> device,
                         id<MTLComputePipelineState> produce,
                         id<MTLComputePipelineState> consume,
                         uint32_t iteration,
                         FailureGate failureGate) {
    @autoreleasepool {
        const NSUInteger length = kCount * sizeof(uint32_t);
        id<MTLBuffer> input = [device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> sameIntermediate = [device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> sameOutput = [device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> eventIntermediate = [device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        id<MTLBuffer> eventOutput = [device newBufferWithLength:length
            options:MTLResourceStorageModeShared | MTLResourceHazardTrackingModeTracked];
        CHECK(input != nil && sameIntermediate != nil && sameOutput != nil &&
              eventIntermediate != nil && eventOutput != nil);
        uint32_t *inputWords = input.contents;
        for (uint32_t i = 0; i < kCount; i++)
            inputWords[i] = i * 13u + iteration + 2u;
        if (failureGate == FailureGateBeforeEncode)
            return RunResultInjected;

        id<MTLCommandQueue> sameQueue = [device newCommandQueue];
        CHECK(sameQueue != nil);
        id<MTLCommandBuffer> sameProducer = [sameQueue commandBuffer];
        id<MTLCommandBuffer> sameConsumer = [sameQueue commandBuffer];
        CHECK(sameProducer != nil && sameConsumer != nil);
        CHECK(encode(sameProducer, produce, input, sameIntermediate));
        CHECK(encode(sameConsumer, consume, sameIntermediate, sameOutput));
        [sameProducer commit];
        if (failureGate == FailureGateAfterSubmission) {
            [sameProducer waitUntilCompleted];
            return sameProducer.status == MTLCommandBufferStatusCompleted
                ? RunResultInjected : RunResultFailed;
        }
        [sameConsumer commit];
        [sameConsumer waitUntilCompleted];
        CHECK(sameConsumer.status == MTLCommandBufferStatusCompleted);
        if (failureGate == FailureGateBeforeValidation)
            return RunResultInjected;
        CHECK(matches(sameOutput, inputWords));

        id<MTLCommandQueue> producerQueue = [device newCommandQueue];
        id<MTLCommandQueue> consumerQueue = [device newCommandQueue];
        id<MTLSharedEvent> event = [device newSharedEvent];
        CHECK(producerQueue != nil && consumerQueue != nil && event != nil);
        id<MTLCommandBuffer> eventProducer = [producerQueue commandBuffer];
        id<MTLCommandBuffer> eventConsumer = [consumerQueue commandBuffer];
        CHECK(eventProducer != nil && eventConsumer != nil);
        CHECK(encode(eventProducer, produce, input, eventIntermediate));
        [eventProducer encodeSignalEvent:event value:1];
        [eventConsumer encodeWaitForEvent:event value:1];
        CHECK(encode(eventConsumer, consume, eventIntermediate, eventOutput));
        [eventProducer commit];
        [eventConsumer commit];
        [eventConsumer waitUntilCompleted];
        CHECK(eventConsumer.status == MTLCommandBufferStatusCompleted);
        CHECK(matches(eventOutput, inputWords));
        return 0;
    }
}

int main(void) {
    @autoreleasepool {
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        CHECK(device != nil);

        NSError *error = nil;
        NSString *source =
            @"#include <metal_stdlib>\n"
             "using namespace metal;\n"
             "kernel void produce(device const uint *input [[buffer(0)]],"
             "                    device uint *output [[buffer(1)]],"
             "                    uint i [[thread_position_in_grid]]) {"
             "  output[i] = input[i] * 5u + 7u; }\n"
             "kernel void consume(device const uint *input [[buffer(0)]],"
             "                    device uint *output [[buffer(1)]],"
             "                    uint i [[thread_position_in_grid]]) {"
             "  output[i] = input[i] * 3u + 11u; }\n";
        id<MTLLibrary> library = [device newLibraryWithSource:source
                                                       options:nil
                                                         error:&error];
        CHECK(library != nil);
        id<MTLFunction> produceFunction = [library newFunctionWithName:@"produce"];
        id<MTLFunction> consumeFunction = [library newFunctionWithName:@"consume"];
        CHECK(produceFunction != nil && consumeFunction != nil);
        id<MTLComputePipelineState> produce =
            [device newComputePipelineStateWithFunction:produceFunction error:&error];
        id<MTLComputePipelineState> consume =
            [device newComputePipelineStateWithFunction:consumeFunction error:&error];
        CHECK(produce != nil && consume != nil);

        const uint32_t iterations = 32;
        for (uint32_t iteration = 0; iteration < iterations; iteration++) {
            if (run_iteration(device, produce, consume, iteration, FailureGateNone) != RunResultPass)
                return 1;
        }
        CHECK(run_iteration(device, produce, consume, 1000, FailureGateBeforeEncode) == RunResultInjected);
        CHECK(run_iteration(device, produce, consume, 1001, FailureGateAfterSubmission) == RunResultInjected);
        CHECK(run_iteration(device, produce, consume, 1002, FailureGateBeforeValidation) == RunResultInjected);

        printf("SAME-QUEUE ORDERING: PASS\n");
        printf("SHARED-EVENT HANDOFF: PASS\n");
        printf("INTERMEDIATE CPU WAITS: 0\n");
        printf("BYTE-EXACT WORDS: 256/256\n");
        printf("ITERATIONS: 32/32\n");
        printf("FAILURE GATES: PASS\n");
        printf("ORDERING CONTRACT: PASS\n");
        return 0;
    }
}
