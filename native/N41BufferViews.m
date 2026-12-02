#import "N41BufferViews.h"
#include <stdint.h>

@implementation N41BufferViews {
    NSMutableDictionary<NSString *, id<MTLTexture>> *_views;
    NSMutableArray<NSString *> *_order;
    NSMutableDictionary<NSString *, NSNumber *> *_costs;

    NSUInteger _retained;
    uint64_t _hits;
    uint64_t _misses;
    uint64_t _refused;
    uint64_t _evicted;
}

static const NSUInteger N41_MAX_ENTRIES = 64;
static const NSUInteger N41_MAX_BYTES = 64 * 1024 * 1024;

- (instancetype)init {
    self = [super init];

    if (self) {
        _views = [NSMutableDictionary new];
        _order = [NSMutableArray new];
        _costs = [NSMutableDictionary new];
    }

    return self;
}

- (void)removeKey:(NSString *)key {
    _retained -= [_costs[key] unsignedIntegerValue];

    [_views removeObjectForKey:key];
    [_costs removeObjectForKey:key];
    [_order removeObject:key];
}

- (id<MTLTexture>)viewForBuffer:(id<MTLBuffer>)buffer
    generation:(uint64_t)generation
    dxgiFormat:(uint32_t)format
    firstElement:(uint64_t)first
    elementCount:(uint64_t)count {

    @synchronized(self) {

        MTLPixelFormat pixelFormat;
        uint64_t unit;

        switch (format) {
            case 3:
                pixelFormat = MTLPixelFormatRGBA32Uint;
                unit = 16;
                break;

            case 12:
                pixelFormat = MTLPixelFormatRGBA16Uint;
                unit = 8;
                break;

            default:
                ++_refused;
                return nil;
        }

        if (!buffer ||
            buffer.storageMode != MTLStorageModeShared ||
            generation == 0 ||
            count == 0 ||
            first > UINT64_MAX / unit ||
            count > UINT64_MAX / unit) {

            ++_refused;
            return nil;
        }

        uint64_t offset = first * unit;
        uint64_t bytes = count * unit;

        NSUInteger alignment =
            [buffer.device
                minimumTextureBufferAlignmentForPixelFormat:
                    pixelFormat];

        if (!alignment ||
            offset % alignment != 0 ||
            bytes > UINT64_MAX - (alignment - 1)) {

            ++_refused;
            return nil;
        }

        uint64_t padded =
            ((bytes + alignment - 1) / alignment) * alignment;

        if (offset > buffer.length ||
            padded > buffer.length - offset) {

            ++_refused;
            return nil;
        }

        NSString *key = [NSString stringWithFormat:
            @"%p:%llu:%u:%llu:%llu",
            (__bridge void *)buffer,
            (unsigned long long)generation,
            format,
            (unsigned long long)first,
            (unsigned long long)count];

        id<MTLTexture> cached = _views[key];

        if (cached) {
            ++_hits;

            [_order removeObject:key];
            [_order addObject:key];

            return cached;
        }

        ++_misses;

        MTLTextureDescriptor *desc =
            [MTLTextureDescriptor
                textureBufferDescriptorWithPixelFormat:
                    pixelFormat
                width:(NSUInteger)count
                resourceOptions:buffer.resourceOptions
                usage:MTLTextureUsageShaderRead |
                      MTLTextureUsageShaderWrite];

        id<MTLTexture> view =
            [buffer newTextureWithDescriptor:desc
                offset:(NSUInteger)offset
                bytesPerRow:(NSUInteger)padded];

        if (!view) {
            ++_refused;
            return nil;
        }

        // Large resources can be used without caching.
        if (buffer.length > N41_MAX_BYTES)
            return view;

        while (_order.count &&
               (_order.count >= N41_MAX_ENTRIES ||
                _retained > N41_MAX_BYTES - buffer.length)) {

            NSString *oldest = _order.firstObject;

            [self removeKey:oldest];

            ++_evicted;
        }

        _views[key] = view;
        _costs[key] = @(buffer.length);
        [_order addObject:key];

        _retained += buffer.length;

        return view;
    }
}

- (void)invalidateBuffer:(id<MTLBuffer>)buffer {

    @synchronized(self) {

        NSString *prefix = [NSString stringWithFormat:
            @"%p:", (__bridge void *)buffer];

        for (NSString *key in [_order copy]) {
            if ([key hasPrefix:prefix])
                [self removeKey:key];
        }
    }
}

- (void)clear {

    @synchronized(self) {
        [_views removeAllObjects];
        [_order removeAllObjects];
        [_costs removeAllObjects];

        _retained = 0;
    }
}

- (NSDictionary *)statistics {

    @synchronized(self) {

        return @{
            @"hits": @(_hits),
            @"misses": @(_misses),
            @"refused": @(_refused),
            @"evicted": @(_evicted),
            @"entries": @(_views.count),
            @"retainedUpperBound": @(_retained)
        };
    }
}

@end
