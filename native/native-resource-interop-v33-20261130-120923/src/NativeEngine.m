#import "NativeEngine.h"

@implementation N31Engine {
    NSMutableDictionary<NSNumber *, id<MTLResource>> *_resources;
    NSMutableDictionary<NSNumber *, id<MTLComputePipelineState>> *_pipelines;
}

- (instancetype)init {
    self = [super init];

    if (!self)
        return nil;

    _device = MTLCreateSystemDefaultDevice();

    if (!_device)
        return nil;

    _queue = [_device newCommandQueue];

    if (!_queue)
        return nil;

    _queue.label = @"3r1 Native Metal V31";

    _resources = [NSMutableDictionary dictionary];
    _pipelines = [NSMutableDictionary dictionary];

    return self;
}

- (BOOL)registerResource:(id<MTLResource>)resource
             identifier:(uint64_t)identifier {

    if (!resource || resource.device != self.device)
        return NO;

    if (_resources[@(identifier)])
        return NO;

    _resources[@(identifier)] = resource;
    return YES;
}

- (id<MTLResource>)resource:(uint64_t)identifier {
    return _resources[@(identifier)];
}

- (BOOL)registerPipeline:(id<MTLComputePipelineState>)pipeline
              identifier:(uint64_t)identifier {

    if (!pipeline || pipeline.device != self.device)
        return NO;

    if (_pipelines[@(identifier)])
        return NO;

    _pipelines[@(identifier)] = pipeline;
    return YES;
}

- (id<MTLComputePipelineState>)pipeline:(uint64_t)identifier {
    return _pipelines[@(identifier)];
}

- (id<MTLCommandBuffer>)begin {
    return [self.queue commandBuffer];
}

- (BOOL)encode:(id<MTLCommandBuffer>)command
      pipeline:(uint64_t)pipelineID
        groups:(MTLSize)groups
       threads:(MTLSize)threads
          bind:(void (^)(id<MTLComputeCommandEncoder>))bind {

    id<MTLComputePipelineState> pipeline =
        [self pipeline:pipelineID];

    if (!command || !pipeline || !bind)
        return NO;

    if (!groups.width || !groups.height || !groups.depth)
        return NO;

    if (!threads.width || !threads.height || !threads.depth)
        return NO;

    NSUInteger limit = pipeline.maxTotalThreadsPerThreadgroup;

    if (threads.width > limit ||
        threads.height > limit / threads.width ||
        threads.depth > limit / (threads.width * threads.height))
        return NO;

    id<MTLComputeCommandEncoder> encoder =
        [command computeCommandEncoder];

    if (!encoder)
        return NO;

    [encoder setComputePipelineState:pipeline];

    bind(encoder);

    [encoder dispatchThreadgroups:groups
            threadsPerThreadgroup:threads];

    [encoder endEncoding];

    return YES;
}

- (void)submit:(id<MTLCommandBuffer>)command {
    [command commit];
}


- (BOOL)unregisterResource:(uint64_t)identifier {
    if (!_resources[@(identifier)])
        return NO;

    [_resources removeObjectForKey:@(identifier)];
    return YES;
}

@end

