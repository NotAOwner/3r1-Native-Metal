#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>

int main(int argc,const char *argv[]) {
    @autoreleasepool {
        if(argc!=5) return 1;

        id<MTLDevice> device=MTLCreateSystemDefaultDevice();
        if(!device || !device.hasUnifiedMemory) return 2;

        NSError *error=nil;

        NSString *path=[NSString stringWithUTF8String:argv[1]];
        NSString *entry=[NSString stringWithUTF8String:argv[2]];

        id<MTLLibrary> library=[device
            newLibraryWithURL:[NSURL fileURLWithPath:path]
            error:&error];

        if(!library) {
            NSLog(@"LIBRARY ERROR: %@",error);
            return 3;
        }

        id<MTLFunction> function=[library
            newFunctionWithName:entry];

        if(!function) return 4;

        id<MTLComputePipelineState> p=[device
            newComputePipelineStateWithFunction:function
            error:&error];

        if(!p) {
            NSLog(@"PIPELINE ERROR: %@",error);
            return 5;
        }

        unsigned long threads=strtoul(argv[3],NULL,10);
        unsigned long memory=strtoul(argv[4],NULL,10);

        if(threads>p.maxTotalThreadsPerThreadgroup)
            return 6;

        if(memory>device.maxThreadgroupMemoryLength)
            return 7;

        printf("NATIVE PSO PASS | THREADS %lu | SIMD %lu\n",
               (unsigned long)p.maxTotalThreadsPerThreadgroup,
               (unsigned long)p.threadExecutionWidth);

        return 0;
    }
}
