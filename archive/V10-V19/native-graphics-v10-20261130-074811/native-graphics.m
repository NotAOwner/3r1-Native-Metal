#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>
#include <stdint.h>

static MTLPixelFormat colorFormat(unsigned dxgi) {

    switch (dxgi) {

        case 0: return MTLPixelFormatInvalid;

        case 2: return MTLPixelFormatRGBA32Float;
        case 3: return MTLPixelFormatRGBA32Uint;
        case 4: return MTLPixelFormatRGBA32Sint;

        case 10: return MTLPixelFormatRGBA16Float;
        case 11: return MTLPixelFormatRGBA16Unorm;
        case 12: return MTLPixelFormatRGBA16Uint;
        case 13: return MTLPixelFormatRGBA16Snorm;
        case 14: return MTLPixelFormatRGBA16Sint;

        case 16: return MTLPixelFormatRG32Float;
        case 17: return MTLPixelFormatRG32Uint;
        case 18: return MTLPixelFormatRG32Sint;

        case 24: return MTLPixelFormatRGB10A2Unorm;
        case 25: return MTLPixelFormatRGB10A2Uint;
        case 26: return MTLPixelFormatRG11B10Float;

        case 28: return MTLPixelFormatRGBA8Unorm;
        case 29: return MTLPixelFormatRGBA8Unorm_sRGB;
        case 30: return MTLPixelFormatRGBA8Uint;
        case 31: return MTLPixelFormatRGBA8Snorm;
        case 32: return MTLPixelFormatRGBA8Sint;

        case 34: return MTLPixelFormatRG16Float;
        case 35: return MTLPixelFormatRG16Unorm;
        case 36: return MTLPixelFormatRG16Uint;
        case 37: return MTLPixelFormatRG16Snorm;
        case 38: return MTLPixelFormatRG16Sint;

        case 41: return MTLPixelFormatR32Float;
        case 42: return MTLPixelFormatR32Uint;
        case 43: return MTLPixelFormatR32Sint;

        case 49: return MTLPixelFormatRG8Unorm;
        case 50: return MTLPixelFormatRG8Uint;
        case 51: return MTLPixelFormatRG8Snorm;
        case 52: return MTLPixelFormatRG8Sint;

        case 54: return MTLPixelFormatR16Float;
        case 56: return MTLPixelFormatR16Unorm;
        case 57: return MTLPixelFormatR16Uint;
        case 58: return MTLPixelFormatR16Snorm;
        case 59: return MTLPixelFormatR16Sint;

        case 61: return MTLPixelFormatR8Unorm;
        case 62: return MTLPixelFormatR8Uint;
        case 63: return MTLPixelFormatR8Snorm;
        case 64: return MTLPixelFormatR8Sint;

        case 87: return MTLPixelFormatBGRA8Unorm;
        case 91: return MTLPixelFormatBGRA8Unorm_sRGB;

        default: return MTLPixelFormatInvalid;
    }
}

static int fail(NSString *message) {

    printf("PSO REFUSED: %s\n", message.UTF8String);

    return 2;
}

int main(int argc, char **argv) {

    @autoreleasepool {

        if (argc != 4) return 1;

        id<MTLDevice> device =
            MTLCreateSystemDefaultDevice();

        if (!device) return fail(@"No Metal device");

        printf("PHYSICAL GPU: %s\n",
               device.name.UTF8String);

        NSString *folder =
            [NSString stringWithUTF8String:argv[1]];

        NSString *manifest =
            [NSString stringWithUTF8String:argv[2]];

        NSString *key =
            [NSString stringWithUTF8String:argv[3]];

        NSData *data = [NSData dataWithContentsOfFile:manifest];

        if (!data) return fail(@"Manifest missing");

        NSError *error = nil;

        NSArray *rows = [
            NSJSONSerialization JSONObjectWithData:data
            options:0 error:&error
        ];

        NSDictionary *row = nil;

        for (NSDictionary *item in rows) {
            if ([item[@"key"] isEqualToString:key]) {
                row = item;
                break;
            }
        }

        if (!row) return fail(@"Pipeline state missing");

        // Do not silently omit an amplification shader.
        if ([row[@"stages"] containsObject:@6]) {
            return fail(@"Amplification stage required");
        }

        if ([row[@"mesh_needs_constants"] boolValue] ||
            [row[@"pixel_needs_constants"] boolValue]) {

            return fail(@"Function specialization required");
        }

        NSString *msPath = [
            folder stringByAppendingPathComponent:
                [key stringByAppendingString:@".linked.ms.metallib"]
        ];

        NSString *psPath = [
            folder stringByAppendingPathComponent:
                [key stringByAppendingString:@".linked.ps.metallib"]
        ];

        id<MTLLibrary> msLib = [
            device newLibraryWithURL:
                [NSURL fileURLWithPath:msPath]
            error:&error
        ];

        if (!msLib) {
            return fail(error.localizedDescription);
        }

        id<MTLLibrary> psLib = [
            device newLibraryWithURL:
                [NSURL fileURLWithPath:psPath]
            error:&error
        ];

        if (!psLib) {
            return fail(error.localizedDescription);
        }

        id<MTLFunction> mesh = [
            msLib newFunctionWithName:row[@"mesh_entry"]
        ];

        id<MTLFunction> pixel = [
            psLib newFunctionWithName:row[@"pixel_entry"]
        ];

        if (!mesh || !pixel) {
            return fail(@"Shader entry point missing");
        }

        printf(
            "FUNCTION TYPES: mesh=%lu pixel=%lu\n",
            (unsigned long)mesh.functionType,
            (unsigned long)pixel.functionType
        );

        if (mesh.functionType != MTLFunctionTypeMesh ||
            pixel.functionType != MTLFunctionTypeFragment) {

            return fail(@"Unexpected Metal shader stage");
        }

        MTLMeshRenderPipelineDescriptor *desc =
            [MTLMeshRenderPipelineDescriptor new];

        desc.label = key;
        desc.meshFunction = mesh;
        desc.fragmentFunction = pixel;

        NSArray *formats = row[@"rt_formats"];

        for (NSUInteger i = 0; i < formats.count; i++) {

            unsigned dxgi =
                [formats[i] unsignedIntValue];

            MTLPixelFormat metal = colorFormat(dxgi);

            if (dxgi != 0 && metal == MTLPixelFormatInvalid) {

                return fail([
                    NSString stringWithFormat:
                        @"Unmapped DXGI color format %u", dxgi
                ]);
            }

            desc.colorAttachments[i].pixelFormat = metal;

            printf(
                "COLOR ATTACHMENT %lu: DXGI %u -> METAL %lu\n",
                (unsigned long)i,
                dxgi,
                (unsigned long)metal
            );
        }

        unsigned depth =
            [row[@"depth_format"] unsignedIntValue];

        switch (depth) {

            case 0:
                break;

            case 40:
                desc.depthAttachmentPixelFormat =
                    MTLPixelFormatDepth32Float;
                break;

            case 55:
                desc.depthAttachmentPixelFormat =
                    MTLPixelFormatDepth16Unorm;
                break;

            case 20:
                desc.depthAttachmentPixelFormat =
                    MTLPixelFormatDepth32Float_Stencil8;

                desc.stencilAttachmentPixelFormat =
                    MTLPixelFormatDepth32Float_Stencil8;
                break;

            case 45:

                if (!device.depth24Stencil8PixelFormatSupported) {
                    return fail(@"D24S8 unavailable");
                }

                desc.depthAttachmentPixelFormat =
                    MTLPixelFormatDepth24Unorm_Stencil8;

                desc.stencilAttachmentPixelFormat =
                    MTLPixelFormatDepth24Unorm_Stencil8;
                break;

            default:
                return fail([
                    NSString stringWithFormat:
                        @"Unmapped depth format %u", depth
                ]);
        }

        NSUInteger samples =
            [row[@"samples"] unsignedIntegerValue];

        if (samples == 0 ||
            ![device supportsTextureSampleCount:samples]) {

            return fail(@"Unsupported sample count");
        }

        if ([desc respondsToSelector:
                NSSelectorFromString(@"setRasterSampleCount:")]) {

            [desc setValue:@(samples)
                    forKey:@"rasterSampleCount"];

        } else if ([desc respondsToSelector:
                    NSSelectorFromString(@"setSampleCount:")]) {

            [desc setValue:@(samples)
                    forKey:@"sampleCount"];

        } else if (samples != 1) {

            return fail(@"Cannot configure sample count");
        }

        NSArray *tg = row[@"mesh_state"][@"tg_size"];

        if ([tg isKindOfClass:NSArray.class] &&
            tg.count == 3) {

            NSUInteger threads =
                [tg[0] unsignedIntegerValue] *
                [tg[1] unsignedIntegerValue] *
                [tg[2] unsignedIntegerValue];

            if (threads > 0) {

                desc.maxTotalThreadsPerMeshThreadgroup =
                    threads;

                printf("MESH THREADGROUP: %lu\n",
                       (unsigned long)threads);
            }
        }

        double start =
            NSProcessInfo.processInfo.systemUptime;

        error = nil;

        id<MTLRenderPipelineState> pipeline = [
            device newRenderPipelineStateWithMeshDescriptor:desc
            options:MTLPipelineOptionNone
            reflection:nil
            error:&error
        ];

        double elapsed =
            NSProcessInfo.processInfo.systemUptime-start;

        if (!pipeline) {

            return fail(
                error.localizedDescription
                    ?: @"Metal pipeline creation failed"
            );
        }

        printf("NATIVE MESH PSO: PASS\n");

        printf(
            "PSO CREATION: %.3f ms\n",
            elapsed*1000.0
        );

        printf(
            "MAX MESH THREADS: %lu\n",
            (unsigned long)
                pipeline.maxTotalThreadsPerMeshThreadgroup
        );

        printf("RESOURCE BINDING: NOT EXECUTED\n");
        printf("DRAW: NOT EXECUTED\n");

        return 0;
    }
}
