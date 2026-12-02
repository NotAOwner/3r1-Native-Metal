#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <stdint.h>
#include <string.h>

typedef struct {
    uint64_t address;
    uint64_t resourceID;
    uint64_t metadata;
} N40Descriptor;

_Static_assert(
    sizeof(N40Descriptor)==24,
    "Metal descriptor ABI"
);

@interface N40Allocation : NSObject

@property(nonatomic,strong) id<MTLBuffer> buffer;
@property(nonatomic,strong) id<MTLTexture> view;
@property(nonatomic) NSUInteger length;

@end

@implementation N40Allocation
@end

@interface N40BufferEngine : NSObject

@property(nonatomic,strong) id<MTLDevice> device;

@property(nonatomic,strong)
    NSMutableDictionary<NSString *,N40Allocation *>
    *allocations;

@property(nonatomic) NSUInteger created;
@property(nonatomic) NSUInteger reused;

-(instancetype)initWithDevice:(id<MTLDevice>)device;

-(N40Allocation *)acquire:(NSString *)key
                    bytes:(NSUInteger)bytes;

-(N40Descriptor)descriptor:(N40Allocation *)allocation;

@end

@implementation N40BufferEngine

-(instancetype)initWithDevice:(id<MTLDevice>)device {

    self=[super init];

    if(self) {

        _device=device;
        _allocations=[NSMutableDictionary dictionary];
    }

    return self;
}

-(N40Allocation *)acquire:(NSString *)key
                    bytes:(NSUInteger)bytes {

    if(!bytes || bytes%16 || bytes>UINT32_MAX)
        return nil;

    N40Allocation *existing=self.allocations[key];

    if(existing) {

        if(existing.length!=bytes)
            return nil;

        self.reused++;

        return existing;
    }

    MTLPixelFormat format=MTLPixelFormatRGBA32Uint;

    NSUInteger alignment=[
        self.device
        minimumTextureBufferAlignmentForPixelFormat:format
    ];

    if(!alignment)
        return nil;

    NSUInteger padded=(
        (bytes+alignment-1)/alignment
    )*alignment;

    MTLResourceOptions options=
        MTLResourceStorageModeShared |
        MTLResourceHazardTrackingModeTracked;

    id<MTLBuffer> buffer=[
        self.device newBufferWithLength:padded
        options:options
    ];

    if(!buffer)
        return nil;

    MTLTextureDescriptor *desc=[
        MTLTextureDescriptor
        textureBufferDescriptorWithPixelFormat:format
        width:bytes/16
        resourceOptions:options
        usage:MTLTextureUsageShaderRead |
              MTLTextureUsageShaderWrite
    ];

    id<MTLTexture> view=[
        buffer newTextureWithDescriptor:desc
        offset:0
        bytesPerRow:padded
    ];

    if(!view)
        return nil;

    if(view.buffer!=buffer)
        return nil;

    N40Allocation *allocation=[
        N40Allocation new
    ];

    allocation.buffer=buffer;
    allocation.view=view;
    allocation.length=bytes;

    self.allocations[key]=allocation;

    self.created++;

    return allocation;
}

-(N40Descriptor)descriptor:(N40Allocation *)allocation {

    MTLResourceID resource=allocation.view.gpuResourceID;

    uint64_t rid=0;

    memcpy(&rid,&resource,sizeof(rid));

    return (N40Descriptor){

        allocation.buffer.gpuAddress,
        rid,
        (UINT64_C(1)<<63) |
            (uint64_t)allocation.length
    };
}

@end
