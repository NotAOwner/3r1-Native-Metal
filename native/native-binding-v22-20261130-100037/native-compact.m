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

int main(int argc,const char *argv[]) {
    @autoreleasepool {

        setvbuf(stdout,NULL,_IONBF,0);

        if(argc!=4) return 1;

        NSString *mode=[NSString
            stringWithUTF8String:argv[2]];

        int pairNumber=atoi(argv[3]);

        BOOL isolated=[mode isEqualToString:@"isolated"];
        BOOL split=[mode isEqualToString:@"split"];
        BOOL fenced=[mode isEqualToString:@"fence"];

        require(pairNumber>=1 && pairNumber<=6,
            @"Pair index");

        NSString *root=[NSString
            stringWithUTF8String:argv[1]];

        id<MTLDevice> device=
            MTLCreateSystemDefaultDevice();

        require(device!=nil &&
                device.hasUnifiedMemory,@"Native UMA");

        require(device.argumentBuffersSupport==
            MTLArgumentBuffersTier2,@"Argument buffer tier");

        printf("GPU: %s\n",device.name.UTF8String);

        id<MTLComputePipelineState> a=pipeline(
            device,[root stringByAppendingPathComponent:
            @"ddff4833d895caf0.metallib"]);

        id<MTLComputePipelineState> b=pipeline(
            device,[root stringByAppendingPathComponent:
            @"811d22a5c9d794db.metallib"]);

        id<MTLCommandQueue> queue=[device newCommandQueue];

        require(queue!=nil,@"Command queue");

        printf("NATIVE MULTIPASS PSO: 2/2 PASS\n");

        for(int i=pairNumber;i<=pairNumber;i++) {
            @autoreleasepool {

                NSString *pair=[root
                    stringByAppendingPathComponent:
                    [NSString stringWithFormat:
                    @"pairs/pair-%02d",i]];

                NSString *p=[pair
                    stringByAppendingPathComponent:
                    @"producer"];

                NSString *c=[pair
                    stringByAppendingPathComponent:
                    @"consumer"];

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

                NSMutableArray *keep=[NSMutableArray array];

                id<MTLCommandBuffer> command=
                    [queue commandBuffer];

                require(command!=nil,@"Command buffer");

                
                id<MTLFence> fence=fenced ?
                    [device newFence] : nil;

                require(!fenced || fence!=nil,
                    @"Fence allocation");

                if(isolated) {
                    intermediateRGBA=makeTexture(
                        device,c,1,
                        MTLPixelFormatRGBA16Float,8);

                    intermediateRG=makeTexture(
                        device,c,0,
                        MTLPixelFormatRG16Float,4);
                } else {

                    encode(device,command,a,p,
                        @[input,intermediateRGBA,
                          intermediateRG],
                        YES,keep,fence);
                }

                if(split) {
                    [command commit];
                    [command waitUntilCompleted];

                    require(command.status==
                        MTLCommandBufferStatusCompleted,
                        @"Producer GPU error");

                    command=[queue commandBuffer];
                    require(command!=nil,
                        @"Second command buffer");
                }

                encode(device,command,b,c,
                    @[intermediateRG,intermediateRGBA,
                      finalRG,finalRGBA],
                    NO,keep,fence);

                [command commit];
                [command waitUntilCompleted];

                require(command.status==
                    MTLCommandBufferStatusCompleted,
                    command.error.description ?:
                        @"GPU failure");

                saveTexture(intermediateRGBA,pair,
                    @"native-producer-1.bin",8);

                saveTexture(intermediateRG,pair,
                    @"native-producer-2.bin",4);

                saveTexture(finalRG,pair,
                    @"native-consumer-2.bin",4);

                saveTexture(finalRGBA,pair,
                    @"native-consumer-3.bin",8);

                
                printf(
                    "PAIR %02d | MODE %s | GPU COMPLETE\n",
                    i,mode.UTF8String
                );

                printf("RETAINED BUFFERS: %lu\n",
                    (unsigned long)keep.count);
            }
        }

        printf("REPLAY COMPLETE\n");

        return 0;
    }
}
