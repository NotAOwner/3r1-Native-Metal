#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

@interface N31Engine : NSObject

@property(nonatomic, strong, readonly) id<MTLDevice> device;
@property(nonatomic, strong, readonly) id<MTLCommandQueue> queue;

- (nullable instancetype)init;

- (BOOL)registerResource:(id<MTLResource>)resource
             identifier:(uint64_t)identifier;

- (nullable id<MTLResource>)resource:(uint64_t)identifier;

- (BOOL)registerPipeline:(id<MTLComputePipelineState>)pipeline
              identifier:(uint64_t)identifier;

- (nullable id<MTLComputePipelineState>)pipeline:(uint64_t)identifier;

- (nullable id<MTLCommandBuffer>)begin;

- (BOOL)encode:(id<MTLCommandBuffer>)command
      pipeline:(uint64_t)pipelineID
        groups:(MTLSize)groups
       threads:(MTLSize)threads
          bind:(void (^)(id<MTLComputeCommandEncoder> encoder))bind;

- (void)submit:(id<MTLCommandBuffer>)command;

- (BOOL)unregisterResource:(uint64_t)identifier;

@end

NS_ASSUME_NONNULL_END
