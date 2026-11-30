#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

typedef struct {
    uint64_t address;
    uint64_t resourceID;
    uint64_t metadata;
} Descriptor;

_Static_assert(sizeof(Descriptor)==24,"Descriptor ABI");

static double nowms(void) {
    return (double)clock_gettime_nsec_np(
        CLOCK_UPTIME_RAW
    ) / 1000000.0;
}

static uint64_t textureID(id<MTLTexture> texture) {
    MTLResourceID rid=texture.gpuResourceID;
    uint64_t value=0;
    _Static_assert(sizeof(rid)==8,"Texture resource ID");
    memcpy(&value,&rid,sizeof(value));
    return value;
}

static NSData *load(NSString *folder,NSString *name) {
    return [NSData dataWithContentsOfFile:
        [folder stringByAppendingPathComponent:name]];
}

static int replay(
    id<MTLDevice> device,
    id<MTLCommandQueue> queue,
    id<MTLComputePipelineState> pipeline,
    NSString *folder,
    BOOL compact
) {
    NSData *input=load(folder,@"input.rgba16f");
    NSData *expected=load(folder,@"output.rgba16f");
    NSData *constants=load(folder,@"constants.bin");
    NSData *userdata=load(folder,@"userdata.bin");

    if(input.length!=96 || expected.length!=8 ||
       constants.length!=224 || userdata.length!=32) {
        fprintf(stderr,"INVALID SNAPSHOT SIZE\n");
        return 1;
    }

    uint32_t words[8];
    memcpy(words,userdata.bytes,32);

    uint32_t original=words[5]/32;

    if(words[5]%32 || original>2097149) {
        fprintf(stderr,"INVALID ORIGINAL HEAP INDEX\n");
        return 1;
    }

    uint32_t base=compact ? 3 : original;

    if(compact)
        words[5]=base*32;

    NSUInteger heapCount=(NSUInteger)base+3;
    NSUInteger heapBytes=heapCount*sizeof(Descriptor);

    if(heapBytes>device.maxBufferLength)
        return 1;

    id<MTLBuffer> heap=[device
        newBufferWithLength:heapBytes
        options:MTLResourceStorageModeShared];

    id<MTLBuffer> cbv=[device
        newBufferWithLength:65536
        options:MTLResourceStorageModeShared];

    id<MTLBuffer> user=[device
        newBufferWithLength:256
        options:MTLResourceStorageModeShared];

    id<MTLBuffer> arguments=[device
        newBufferWithLength:256
        options:MTLResourceStorageModeShared];

    if(!heap || !cbv || !user || !arguments)
        return 1;

    memset(heap.contents,0,heapBytes);
    memset(cbv.contents,0,65536);
    memset(user.contents,0,256);
    memset(arguments.contents,0,256);

    memcpy(cbv.contents,constants.bytes,224);
    memcpy(user.contents,words,32);

    MTLTextureDescriptor *srcDesc=
        [MTLTextureDescriptor
         texture2DDescriptorWithPixelFormat:
         MTLPixelFormatRGBA16Float
         width:4 height:3 mipmapped:NO];

    srcDesc.storageMode=MTLStorageModeShared;
    srcDesc.usage=MTLTextureUsageShaderRead;

    MTLTextureDescriptor *dstDesc=
        [MTLTextureDescriptor
         texture2DDescriptorWithPixelFormat:
         MTLPixelFormatRGBA16Float
         width:1 height:1 mipmapped:NO];

    dstDesc.storageMode=MTLStorageModeShared;
    dstDesc.usage=MTLTextureUsageShaderRead |
                  MTLTextureUsageShaderWrite;

    id<MTLTexture> src=[device
        newTextureWithDescriptor:srcDesc];

    id<MTLTexture> dst=[device
        newTextureWithDescriptor:dstDesc];

    if(!src || !dst)
        return 1;

    [src replaceRegion:MTLRegionMake2D(0,0,4,3)
        mipmapLevel:0
        withBytes:input.bytes
        bytesPerRow:32];

    uint16_t poison[4]={
        0x3555,0x3666,0x3777,0x3888
    };

    [dst replaceRegion:MTLRegionMake2D(0,0,1,1)
        mipmapLevel:0
        withBytes:poison
        bytesPerRow:8];

    Descriptor *table=heap.contents;

    table[base]=(Descriptor){
        0,textureID(src),0
    };

    table[base+1]=(Descriptor){
        0,textureID(dst),0
    };

    table[base+2]=(Descriptor){
        cbv.gpuAddress,0,224
    };

    Descriptor *top=arguments.contents;

    top[0]=(Descriptor){
        user.gpuAddress,0,32
    };

    double start=nowms();

    id<MTLCommandBuffer> command=
        [queue commandBuffer];

    id<MTLComputeCommandEncoder> encoder=
        [command computeCommandEncoder];

    if(!command || !encoder)
        return 1;

    [encoder setComputePipelineState:pipeline];

    [encoder setBuffer:heap offset:0 atIndex:0];
    [encoder setBuffer:arguments offset:0 atIndex:2];

    [encoder useResource:src
        usage:MTLResourceUsageRead];

    [encoder useResource:dst
        usage:MTLResourceUsageRead |
              MTLResourceUsageWrite];

    [encoder useResource:cbv
        usage:MTLResourceUsageRead];

    [encoder useResource:user
        usage:MTLResourceUsageRead];

    [encoder
        dispatchThreadgroups:MTLSizeMake(1,1,1)
        threadsPerThreadgroup:MTLSizeMake(16,16,1)];

    [encoder endEncoding];

    [command commit];
    [command waitUntilCompleted];

    double elapsed=nowms()-start;

    if(command.status!=MTLCommandBufferStatusCompleted) {
        fprintf(stderr,"GPU ERROR: %s\n",
            command.error.description.UTF8String);
        return 1;
    }

    uint16_t actual[4];

    [dst getBytes:actual
        bytesPerRow:8
        fromRegion:MTLRegionMake2D(0,0,1,1)
        mipmapLevel:0];

    uint16_t reference[4];
    memcpy(reference,expected.bytes,8);

    BOOL equal=memcmp(actual,reference,8)==0;

    printf(
        "%s | %s | INDEX %u | HEAP BYTES %zu\n",
        folder.lastPathComponent.UTF8String,
        compact ? "COMPACT" : "ORIGINAL",
        base,(size_t)heapBytes
    );

    printf("REFERENCE HEX:");
    for(int i=0;i<4;i++)
        printf(" %04x",reference[i]);

    printf("\nNATIVE HEX:");
    for(int i=0;i<4;i++)
        printf(" %04x",actual[i]);

    printf("\nTOTAL MS: %.3f",elapsed);

    double gpu=(command.GPUEndTime-
                command.GPUStartTime)*1000.0;

    printf("\nGPU MS: %.3f\n",gpu);

    printf("BYTE EXACT: %s\n\n",
        equal ? "PASS" : "FAIL");

    NSString *filename=compact ?
        @"native-compact.rgba16f" :
        @"native-original.rgba16f";

    NSData *result=[NSData dataWithBytes:actual
                                 length:8];

    if(![result writeToFile:
        [folder stringByAppendingPathComponent:filename]
        atomically:YES])
        return 1;

    return equal ? 0 : 2;
}

int main(int argc,const char *argv[]) {
    @autoreleasepool {
        setvbuf(stdout,NULL,_IONBF,0);

        if(argc!=3)
            return 1;

        NSString *libraryPath=
            [NSString stringWithUTF8String:argv[1]];

        NSString *snapshotRoot=
            [NSString stringWithUTF8String:argv[2]];

        id<MTLDevice> device=
            MTLCreateSystemDefaultDevice();

        if(!device || !device.hasUnifiedMemory)
            return 1;

        if(device.argumentBuffersSupport!=
           MTLArgumentBuffersTier2)
            return 1;

        printf("GPU: %s\n",device.name.UTF8String);
        printf("NATIVE UMA: PASS\n");

        NSError *error=nil;

        id<MTLLibrary> library=[device
            newLibraryWithURL:
            [NSURL fileURLWithPath:libraryPath]
            error:&error];

        if(!library) {
            NSLog(@"Library error: %@",error);
            return 1;
        }

        id<MTLFunction> function=
            [library newFunctionWithName:@"main"];

        if(!function)
            return 1;

        id<MTLComputePipelineState> pipeline=
            [device newComputePipelineStateWithFunction:
             function error:&error];

        if(!pipeline) {
            NSLog(@"Pipeline error: %@",error);
            return 1;
        }

        if(pipeline.maxTotalThreadsPerThreadgroup<256)
            return 1;

        id<MTLCommandQueue> queue=
            [device newCommandQueue];

        if(!queue)
            return 1;

        printf("REAL GAME COMPUTE PIPELINE: PASS\n");
        printf("THREADGROUP: 16x16x1\n\n");

        int pass=0;
        int runs=0;

        for(int i=1;i<=3;i++) {
            for(int mode=0;mode<2;mode++) {
                @autoreleasepool {
                    NSString *folder=[snapshotRoot
                        stringByAppendingPathComponent:
                        [NSString stringWithFormat:
                         @"snapshot-%d",i]];

                    int result=replay(
                        device,queue,pipeline,
                        folder,mode==1
                    );

                    runs++;

                    if(result==0)
                        pass++;
                    else if(result==1)
                        return 1;
                }
            }
        }

        printf("EXACT REPLAYS: %d/%d\n",pass,runs);

        return pass==6 ? 0 : 2;
    }
}
