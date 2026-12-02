#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

@interface N41BufferViews : NSObject

- (nullable id<MTLTexture>)viewForBuffer:
    (id<MTLBuffer>)buffer
    generation:(uint64_t)generation
    dxgiFormat:(uint32_t)format
    firstElement:(uint64_t)first
    elementCount:(uint64_t)count;

- (void)invalidateBuffer:(id<MTLBuffer>)buffer;

- (void)clear;

- (NSDictionary *)statistics;

@end

NS_ASSUME_NONNULL_END
