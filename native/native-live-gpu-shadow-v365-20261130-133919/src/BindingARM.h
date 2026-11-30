#import "NativeEngine.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    uint64_t address;
    uint64_t resourceID;
    uint64_t metadata;
} Descriptor;

_Static_assert(sizeof(Descriptor)==24,"Descriptor ABI");

static void require(BOOL condition,NSString *message) {
    if(!condition) {
        fprintf(stderr,"ERROR: %s\n",message.UTF8String);
        exit(1);
    }
}

static NSData *load(NSString *folder,NSString *name) {
    NSData *data=[NSData dataWithContentsOfFile:
        [folder stringByAppendingPathComponent:name]];
    require(data!=nil,name);
    return data;
}

static uint64_t rid(id<MTLTexture> texture) {
    MTLResourceID value=texture.gpuResourceID;
    uint64_t result;
    memcpy(&result,&value,8);
    return result;
}

static id<MTLTexture> makeTexture(
    id<MTLDevice> device,
    NSString *folder,
    NSUInteger slot,
    MTLPixelFormat format,
    NSUInteger bpp
) {
    NSData *data=load(folder,
        [NSString stringWithFormat:@"pre-%lu.bin",
         (unsigned long)slot]);

    require(data.length==256*256*bpp,@"Texture size");

    MTLTextureDescriptor *desc=
        [MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:format
        width:256 height:256 mipmapped:NO];

    desc.storageMode=MTLStorageModeShared;
    desc.hazardTrackingMode=MTLHazardTrackingModeTracked;

    desc.usage=MTLTextureUsageShaderRead |
               MTLTextureUsageShaderWrite;

    id<MTLTexture> texture=
        [device newTextureWithDescriptor:desc];

    require(texture!=nil,@"Texture allocation");

    [texture replaceRegion:MTLRegionMake2D(0,0,256,256)
        mipmapLevel:0
        withBytes:data.bytes
        bytesPerRow:256*bpp];

    return texture;
}

static id<MTLBuffer> buffer(
    id<MTLDevice> device,
    NSUInteger bytes
) {
    id<MTLBuffer> b=[device newBufferWithLength:bytes
        options:MTLResourceStorageModeShared];

    require(b!=nil,@"Buffer allocation");

    memset(b.contents,0,bytes);
    return b;
}

static id<MTLComputePipelineState> pipeline(
    id<MTLDevice> device,
    NSString *path
) {
    NSError *error=nil;

    id<MTLLibrary> library=[device
        newLibraryWithURL:[NSURL fileURLWithPath:path]
        error:&error];

    require(library!=nil,error.description ?: @"Library");

    id<MTLFunction> fn=[library newFunctionWithName:@"main"];

    require(fn!=nil,@"Entry point");

    id<MTLComputePipelineState> p=[device
        newComputePipelineStateWithFunction:fn
        error:&error];

    require(p!=nil,error.description ?: @"Pipeline");

    require(p.maxTotalThreadsPerThreadgroup>=256,
        @"Threadgroup capacity");

    return p;
}

static void encode(
    id<MTLDevice> device,
    id<MTLCommandBuffer> command,
    id<MTLComputePipelineState> pipeline,
    NSString *folder,
    NSArray<id<MTLTexture>> *textures,
    BOOL producer,
    NSMutableArray *keep,
    id<MTLFence> fence
) {
    NSData *userdata=load(folder,@"userdata.bin");

    require(userdata.length>=20 &&
            userdata.length<=256 &&
            userdata.length%4==0,@"User data");

    uint32_t baseBytes;
    memcpy(&baseBytes,
        (const uint8_t *)userdata.bytes+16,4);

    require(baseBytes%32==0,@"Heap alignment");

    uint32_t base=baseBytes/32;
    if(!producer)
        base=3;


    require(base<=2097148,@"Heap index");
    require(textures.count==(producer?3:4),
        @"Descriptor count");

    // Preserve the original heap indices.
    // Each pass has its own descriptor table.
    id<MTLBuffer> heap=buffer(
        device,(NSUInteger)(base+4)*24);

    id<MTLBuffer> user=buffer(device,256);
    id<MTLBuffer> arguments=buffer(device,256);

    memcpy(user.contents,userdata.bytes,userdata.length);
    if(!producer)
        ((uint32_t *)user.contents)[4]=base*32;


    Descriptor *table=heap.contents;

    for(NSUInteger i=0;i<textures.count;i++) {
        table[base+i]=(Descriptor){
            0,rid(textures[i]),0
        };
    }

    id<MTLBuffer> constants=nil;

    if(producer) {
        NSData *data=load(folder,@"constants.bin");

        require(data.length==112,@"Producer constants");

        constants=buffer(device,65536);

        memcpy(constants.contents,data.bytes,data.length);

        table[base+3]=(Descriptor){
            constants.gpuAddress,0,data.length
        };
    }

    Descriptor *top=arguments.contents;

    top[0]=(Descriptor){
        user.gpuAddress,0,userdata.length
    };

    [keep addObjectsFromArray:@[heap,user,arguments]];
    if(constants) [keep addObject:constants];

    id<MTLComputeCommandEncoder> encoder=
        [command computeCommandEncoder];

    require(encoder!=nil,@"Compute encoder");

    if(fence && !producer)
        [encoder waitForFence:fence];

    [encoder setComputePipelineState:pipeline];

    [encoder setBuffer:heap offset:0 atIndex:0];
    [encoder setBuffer:arguments offset:0 atIndex:2];

    [encoder useResource:user
        usage:MTLResourceUsageRead];

    if(constants) {
        [encoder useResource:constants
            usage:MTLResourceUsageRead];
    }

    for(NSUInteger i=0;i<textures.count;i++) {

        BOOL write=producer ? i>=1 : i>=2;

        [encoder useResource:textures[i]
            usage:write ?
                MTLResourceUsageRead |
                MTLResourceUsageWrite :
                MTLResourceUsageRead];
    }

    MTLSize groups=producer ?
        MTLSizeMake(1,256,1) :
        MTLSizeMake(256,1,1);

    MTLSize threads=producer ?
        MTLSizeMake(256,1,1) :
        MTLSizeMake(1,256,1);

    [encoder dispatchThreadgroups:groups
        threadsPerThreadgroup:threads];

    if(fence && producer)
        [encoder updateFence:fence];

    [encoder endEncoding];
}

static void saveTexture(
    id<MTLTexture> texture,
    NSString *folder,
    NSString *name,
    NSUInteger bpp
) {
    NSMutableData *data=[NSMutableData
        dataWithLength:256*256*bpp];

    [texture getBytes:data.mutableBytes
        bytesPerRow:256*bpp
        fromRegion:MTLRegionMake2D(0,0,256,256)
        mipmapLevel:0];

    require([data writeToFile:
        [folder stringByAppendingPathComponent:name]
        atomically:YES],@"Result write");
}


static void encodeNative(
    N31Engine *engine,
    id<MTLCommandBuffer> command,
    uint64_t pipelineID,
    NSString *folder,
    NSArray<id<MTLTexture>> *textures,
    BOOL producer,
    NSMutableArray *keep, NSData *liveUser
) {
    id<MTLDevice> device=engine.device;
NSData *userdata=liveUser ?: load(folder,@"userdata.bin");

    require(userdata.length>=20 &&
            userdata.length<=256 &&
            userdata.length%4==0,@"User data");

    uint32_t baseBytes;
    memcpy(&baseBytes,
        (const uint8_t *)userdata.bytes+16,4);

    require(baseBytes%32==0,@"Heap alignment");

    uint32_t base=baseBytes/32;
    if(!producer)
        base=3;


    require(base<=2097148,@"Heap index");
    require(textures.count==(producer?3:4),
        @"Descriptor count");

    // Preserve the original heap indices.
    // Each pass has its own descriptor table.
    id<MTLBuffer> heap=buffer(
        device,(NSUInteger)(base+4)*24);

    id<MTLBuffer> user=buffer(device,256);
    id<MTLBuffer> arguments=buffer(device,256);

    memcpy(user.contents,userdata.bytes,userdata.length);
    if(!producer)
        ((uint32_t *)user.contents)[4]=base*32;


    Descriptor *table=heap.contents;

    for(NSUInteger i=0;i<textures.count;i++) {
        table[base+i]=(Descriptor){
            0,rid(textures[i]),0
        };
    }

    id<MTLBuffer> constants=nil;

    if(producer) {
        NSData *data=load(folder,@"constants.bin");

        require(data.length==112,@"Producer constants");

        constants=buffer(device,65536);

        memcpy(constants.contents,data.bytes,data.length);

        table[base+3]=(Descriptor){
            constants.gpuAddress,0,data.length
        };
    }

    Descriptor *top=arguments.contents;

    top[0]=(Descriptor){
        user.gpuAddress,0,userdata.length
    };

    [keep addObjectsFromArray:@[heap,user,arguments]];
    if(constants) [keep addObject:constants];

    MTLSize groups=producer ?
        MTLSizeMake(1,256,1) :
        MTLSizeMake(256,1,1);

    MTLSize threads=producer ?
        MTLSizeMake(256,1,1) :
        MTLSizeMake(1,256,1);

    

    BOOL ok=[engine encode:command
                  pipeline:pipelineID
                    groups:groups
                   threads:threads
                      bind:^(id<MTLComputeCommandEncoder> encoder) {
[encoder setBuffer:heap offset:0 atIndex:0];
    [encoder setBuffer:arguments offset:0 atIndex:2];

    [encoder useResource:user
        usage:MTLResourceUsageRead];

    if(constants) {
        [encoder useResource:constants
            usage:MTLResourceUsageRead];
    }

    for(NSUInteger i=0;i<textures.count;i++) {

        BOOL write=producer ? i>=1 : i>=2;

        [encoder useResource:textures[i]
            usage:write ?
                MTLResourceUsageRead |
                MTLResourceUsageWrite :
                MTLResourceUsageRead];
    }

    
    }];

    require(ok,@"Native engine encode");
}

