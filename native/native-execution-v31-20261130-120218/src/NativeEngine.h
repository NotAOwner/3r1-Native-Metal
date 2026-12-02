#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

@interface N31Engine : NSObject

@property(nonatomic, strong, readonly) id<MTLDevice> device;
@property(nonatomic, strong, readonly) id<MTLCommandQueue> queue;

- (nullable instancetype)init;

- (nullable instancetype)initWithDevice:(id<MTLDevice>)device
                                  queue:(id<MTLCommandQueue>)queue;

- (BOOL)registerResource:(nullable id<MTLResource>)resource
             identifier:(uint64_t)identifier;

- (nullable id<MTLResource>)resource:(uint64_t)identifier;

- (BOOL)registerPipeline:(nullable id<MTLComputePipelineState>)pipeline
              identifier:(uint64_t)identifier;

- (nullable id<MTLComputePipelineState>)pipeline:(uint64_t)identifier;

- (nullable id<MTLCommandBuffer>)begin;

- (BOOL)encode:(nullable id<MTLCommandBuffer>)command
      pipeline:(uint64_t)pipelineID
        groups:(MTLSize)groups
       threads:(MTLSize)threads
          bind:(void (^ _Nullable)(id<MTLComputeCommandEncoder> encoder))bind;

- (void)submit:(id<MTLCommandBuffer>)command;

@end

NS_ASSUME_NONNULL_END
