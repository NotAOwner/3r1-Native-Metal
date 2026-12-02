#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>

int main(int argc, char **argv) {

    @autoreleasepool {

        if (argc != 2) return 1;

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        if (!device) return 2;

        printf("PHYSICAL GPU: %s\n",
               device.name.UTF8String);

        NSString *folder =
            [NSString stringWithUTF8String:argv[1]];

        NSArray<NSString *> *files = [
            NSFileManager.defaultManager
            contentsOfDirectoryAtPath:folder
            error:nil
        ];

        unsigned loaded = 0;
        unsigned total = 0;
        unsigned computeOK = 0;
        unsigned computeTotal = 0;

        for (NSString *file in files) {

            if (![file hasSuffix:@".metallib"])
                continue;

            total++;

            @autoreleasepool {

                NSError *error = nil;

                NSURL *url = [NSURL fileURLWithPath:
                    [folder stringByAppendingPathComponent:file]
                ];

                id<MTLLibrary> library = [
                    device newLibraryWithURL:url
                    error:&error
                ];

                if (!library) {

                    printf(
                        "LOAD REFUSED: %s | %s\n",
                        file.UTF8String,
                        error.localizedDescription.UTF8String
                    );

                    continue;
                }

                loaded++;

                printf("LIBRARY PASS: %s\n",
                       file.UTF8String);

                for (NSString *name in library.functionNames) {

                    id<MTLFunction> function = [
                        library newFunctionWithName:name
                    ];

                    if (!function) continue;

                    if (
                        function.functionType !=
                        MTLFunctionTypeKernel
                    ) continue;

                    computeTotal++;

                    error = nil;

                    id<MTLComputePipelineState> pipeline = [
                        device
                        newComputePipelineStateWithFunction:function
                        error:&error
                    ];

                    if (pipeline) {
                        computeOK++;

                        printf(
                            "COMPUTE PIPELINE PASS: %s | %s\n",
                            file.UTF8String,
                            name.UTF8String
                        );
                    } else {

                        printf(
                            "COMPUTE PIPELINE REFUSED: %s | %s\n",
                            file.UTF8String,
                            error.localizedDescription.UTF8String
                        );
                    }
                }
            }
        }

        printf("NATIVE LIBRARIES: %u/%u\n",
               loaded, total);

        printf("NATIVE COMPUTE PIPELINES: %u/%u\n",
               computeOK, computeTotal);

        printf("GPU DISPATCH: NOT ATTEMPTED\n");

        return total > 0 && loaded == total ? 0 : 3;
    }
}
