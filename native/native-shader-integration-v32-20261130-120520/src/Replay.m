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
    NSMutableArray *keep
) {
    id<MTLDevice> device=engine.device;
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

int main(int argc,const char *argv[]) {
    @autoreleasepool {

        if(argc!=4) return 1;

        NSString *root=@(argv[1]);
        NSString *output=@(argv[2]);

        BOOL native=strcmp(argv[3],"native")==0;

        require(native || strcmp(argv[3],"reference")==0,
                @"Execution mode");

        N31Engine *engine=
            native ? [[N31Engine alloc] init] : nil;

        if(native)
            require(engine!=nil,@"V31 engine");

        id<MTLDevice> device=native ?
            engine.device : MTLCreateSystemDefaultDevice();

        require(device!=nil && device.hasUnifiedMemory,
                @"Metal UMA");

        require(device.argumentBuffersSupport==
                MTLArgumentBuffersTier2,@"Argument buffer tier");

        id<MTLCommandQueue> queue=native ?
            engine.queue : [device newCommandQueue];

        require(queue!=nil,@"Command queue");

        id<MTLComputePipelineState> a=pipeline(
            device,[root stringByAppendingPathComponent:
            @"ddff4833d895caf0.metallib"]);

        id<MTLComputePipelineState> b=pipeline(
            device,[root stringByAppendingPathComponent:
            @"811d22a5c9d794db.metallib"]);

        if(native) {
            require([engine registerPipeline:a identifier:1],
                    @"Producer pipeline registry");

            require([engine registerPipeline:b identifier:2],
                    @"Consumer pipeline registry");
        }

        printf("GPU: %s\n",device.name.UTF8String);
        printf("MODE: %s\n",argv[3]);
        printf("REAL PIPELINES: 2\n");

        for(int i=1;i<=6;i++) {
            @autoreleasepool {

                NSString *name=[NSString stringWithFormat:
                    @"pair-%02d",i];

                NSString *pair=[root
                    stringByAppendingPathComponent:
                    [@"pairs" stringByAppendingPathComponent:name]];

                NSString *p=[pair
                    stringByAppendingPathComponent:@"producer"];

                NSString *c=[pair
                    stringByAppendingPathComponent:@"consumer"];

                NSString *destination=[output
                    stringByAppendingPathComponent:name];

                NSError *error=nil;

                BOOL created=[[NSFileManager defaultManager]
                    createDirectoryAtPath:destination
                    withIntermediateDirectories:YES
                    attributes:nil error:&error];

                require(created,error.description ?: @"Output");

                id<MTLTexture> input=makeTexture(
                    device,p,0,MTLPixelFormatRG32Float,8);

                id<MTLTexture> intermediateRGBA=makeTexture(
                    device,p,1,MTLPixelFormatRGBA16Float,8);

                id<MTLTexture> intermediateRG=makeTexture(
                    device,p,2,MTLPixelFormatRG16Float,4);

                id<MTLTexture> finalRG=makeTexture(
                    device,c,2,MTLPixelFormatRG16Float,4);

                id<MTLTexture> finalRGBA=makeTexture(
                    device,c,3,MTLPixelFormatRGBA16Float,8);

                if(native) {
                    NSArray<id<MTLTexture>> *resources=@[
                        input,intermediateRGBA,intermediateRG,
                        finalRG,finalRGBA
                    ];

                    uint64_t base=(uint64_t)i*100;

                    for(NSUInteger j=0;j<resources.count;j++) {
                        require([engine
                            registerResource:resources[j]
                            identifier:base+j],@"Resource registry");

                        require([engine resource:base+j]==
                            resources[j],@"Resource identity");
                    }

                    input=(id<MTLTexture>)[engine resource:base];
                    intermediateRGBA=(id<MTLTexture>)
                        [engine resource:base+1];
                    intermediateRG=(id<MTLTexture>)
                        [engine resource:base+2];
                    finalRG=(id<MTLTexture>)
                        [engine resource:base+3];
                    finalRGBA=(id<MTLTexture>)
                        [engine resource:base+4];
                }

                NSMutableArray *keep=[NSMutableArray array];

                id<MTLCommandBuffer> first=native ?
                    [engine begin] : [queue commandBuffer];

                require(first!=nil,@"First command buffer");

                NSArray *producer=@[
                    input,intermediateRGBA,intermediateRG
                ];

                NSArray *consumer=@[
                    intermediateRG,intermediateRGBA,
                    finalRG,finalRGBA
                ];

                id<MTLCommandBuffer> second=first;

                if(native) {

                    encodeNative(engine,first,1,p,
                                 producer,YES,keep);

                    [engine submit:first];

                    // No intermediate CPU wait or copy.

                    second=[engine begin];

                    require(second!=nil,@"Second command buffer");

                    encodeNative(engine,second,2,c,
                                 consumer,NO,keep);

                    [engine submit:second];

                } else {

                    encode(device,first,a,p,
                           producer,YES,keep,nil);

                    encode(device,first,b,c,
                           consumer,NO,keep,nil);

                    [first commit];
                }

                [second waitUntilCompleted];

                require(first.status==
                    MTLCommandBufferStatusCompleted,
                    first.error.description ?: @"Producer GPU");

                require(second.status==
                    MTLCommandBufferStatusCompleted,
                    second.error.description ?: @"Consumer GPU");

                saveTexture(intermediateRGBA,destination,
                            @"producer-1.bin",8);

                saveTexture(intermediateRG,destination,
                            @"producer-2.bin",4);

                saveTexture(finalRG,destination,
                            @"consumer-2.bin",4);

                saveTexture(finalRGBA,destination,
                            @"consumer-3.bin",8);

                printf("PAIR %02d | GPU COMPLETE | RETAINED %lu\n",
                       i,(unsigned long)keep.count);
            }
        }

        printf("REAL GAME SHADER DISPATCHES: 12\n");
        printf("REPLAY COMPLETE\n");

        return 0;
    }
}
