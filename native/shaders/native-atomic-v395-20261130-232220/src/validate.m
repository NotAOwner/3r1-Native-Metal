#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

int main(int argc, char **argv) {
    @autoreleasepool {

        if (argc != 2) return 1;

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        if (!device) return 2;

        NSError *error = nil;

        NSString *path =
            [NSString stringWithUTF8String:argv[1]];

        id<MTLLibrary> library =
            [device newLibraryWithURL:
                [NSURL fileURLWithPath:path]
                error:&error];

        if (!library) {
            NSLog(@"LIBRARY REFUSED: %@",error);
            return 3;
        }

        id<MTLFunction> function =
            [library newFunctionWithName:@"main"];

        if (!function) return 4;

        id<MTLComputePipelineState> pso =
            [device newComputePipelineStateWithFunction:function
                error:&error];

        if (!pso) {
            NSLog(@"PSO REFUSED: %@",error);
            return 5;
        }

        printf("PSO PASS | GPU %s | SIMD %lu | MAX THREADS %lu\n",
            device.name.UTF8String,
            (unsigned long)pso.threadExecutionWidth,
            (unsigned long)pso.maxTotalThreadsPerThreadgroup);

        return 0;
    }
}
