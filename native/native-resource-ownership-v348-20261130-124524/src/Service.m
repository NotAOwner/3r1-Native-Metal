#import "NativeEngine.h"

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <IOSurface/IOSurface.h>
#import <CoreVideo/CoreVideo.h>

#include <xpc/xpc.h>
#include <unistd.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static N31Engine *engine;

static BOOL inspect(
    IOSurfaceRef surface,
    const char *name
) {

    BOOL rg=strcmp(name,"RG16_FLOAT")==0;
    BOOL rgba=strcmp(name,"RGBA16_FLOAT")==0;

    if(!rg && !rgba)
        return NO;

    NSUInteger bpp=rg?4:8;
    NSUInteger row=256*bpp;
    NSUInteger total=row*256;

    uint32_t expectedFormat=rg?
        kCVPixelFormatType_TwoComponent16Half:
        kCVPixelFormatType_64RGBAHalf;

    if(IOSurfaceGetWidth(surface)!=256 ||
        IOSurfaceGetHeight(surface)!=256 ||
        IOSurfaceGetBytesPerElement(surface)!=bpp ||
        IOSurfaceGetPixelFormat(surface)!=expectedFormat)
        return NO;

    MTLTextureDescriptor *d=
        [MTLTextureDescriptor
            texture2DDescriptorWithPixelFormat:
                rg?MTLPixelFormatRG16Float:
                   MTLPixelFormatRGBA16Float
            width:256 height:256 mipmapped:NO];

    d.storageMode=MTLStorageModeShared;

    d.usage=MTLTextureUsageShaderRead |
            MTLTextureUsageShaderWrite;

    id<MTLTexture> texture=
        [engine.device newTextureWithDescriptor:d
            iosurface:surface plane:0];

    if(!texture || !texture.iosurface ||
       IOSurfaceGetID(texture.iosurface)!=IOSurfaceGetID(surface))
        return NO;

    printf("N348 ARM64 IMPORT: %s id=%u\n",
        name,IOSurfaceGetID(surface));

    id<MTLBuffer> readback=
        [engine.device newBufferWithLength:total
            options:MTLResourceStorageModeShared];

    id<MTLCommandBuffer> first=[engine begin];

    id<MTLBlitCommandEncoder> blit=
        [first blitCommandEncoder];

    if(!readback || !first || !blit)
        return NO;

    [blit copyFromTexture:texture
        sourceSlice:0
        sourceLevel:0
        sourceOrigin:MTLOriginMake(0,0,0)
        sourceSize:MTLSizeMake(256,256,1)
        toBuffer:readback
        destinationOffset:0
        destinationBytesPerRow:row
        destinationBytesPerImage:total];

    [blit endEncoding];

    [engine submit:first];
    [first waitUntilCompleted];

    if(first.status!=MTLCommandBufferStatusCompleted) {

        NSLog(@"N348 READBACK GPU ERROR: %@",first.error);

        return NO;
    }

    const uint8_t *data=readback.contents;

    NSUInteger exact=0;

    for(NSUInteger y=0;y<256;y++) {

        for(NSUInteger x=0;x<row;x++) {

            exact+=data[y*row+x]==
                (uint8_t)(x*13+y*7+19);
        }
    }

    printf("ARM64 INPUT EXACT: %s %lu/%lu\n",
        name,(unsigned long)exact,(unsigned long)total);

    if(exact!=total)
        return NO;

    // Modify the imported texture itself using
    // the persistent ARM64 Metal engine.

    id<MTLCommandBuffer> second=[engine begin];

    if(!second) return NO;

    BOOL encoded=[engine encode:second
        pipeline:1
        groups:MTLSizeMake(32,32,1)
        threads:MTLSizeMake(8,8,1)
        bind:^(id<MTLComputeCommandEncoder> e) {

            [e setTexture:texture atIndex:0];

        }];

    if(!encoded)
        return NO;

    [engine submit:second];
    [second waitUntilCompleted];

    if(second.status!=MTLCommandBufferStatusCompleted) {

        NSLog(@"N348 COMPUTE ERROR: %@",second.error);

        return NO;
    }

    printf("ARM64 NATIVE COMPUTE WRITE: %s PASS\n",name);

    fflush(stdout);

    return YES;
}

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=2) return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        engine=[[N31Engine alloc] init];

        if(!engine) return 2;

        NSString *source=
            @"#include <metal_stdlib>\n"
             "using namespace metal;\n"
             "kernel void replace_texture("
             "texture2d<half,access::write> t [[texture(0)]],"
             "uint2 p [[thread_position_in_grid]]) {"
             "t.write(half4(half(1.0)),p);"
             "}\n";

        NSError *error=nil;

        id<MTLLibrary> library=
            [engine.device newLibraryWithSource:source
                options:nil error:&error];

        if(!library) {
            NSLog(@"%@",error);
            return 3;
        }

        id<MTLFunction> fn=
            [library newFunctionWithName:@"replace_texture"];

        if(!fn) return 4;

        id<MTLComputePipelineState> p=
            [engine.device newComputePipelineStateWithFunction:fn
                error:&error];

        if(!p ||
            ![engine registerPipeline:p identifier:1]) {

            NSLog(@"%@",error);
            return 5;
        }

        xpc_connection_t listener=
            xpc_connection_create_mach_service(
                argv[1],
                dispatch_get_main_queue(),
                XPC_CONNECTION_MACH_SERVICE_LISTENER);

        if(!listener)
            return 6;

        xpc_connection_set_event_handler(
            listener,^(xpc_object_t peer) {

            if(xpc_get_type(peer)!=XPC_TYPE_CONNECTION)
                return;

            xpc_connection_set_event_handler(
                peer,^(xpc_object_t message) {

                @autoreleasepool {

                    if(xpc_get_type(message)!=XPC_TYPE_DICTIONARY)
                        return;

                    xpc_object_t reply=
                        xpc_dictionary_create_reply(message);

                    if(!reply) return;

                    BOOL ok=NO;

                    if(xpc_connection_get_euid(peer)==getuid()) {

                        const char *name=
                            xpc_dictionary_get_string(message,"name");

                        xpc_object_t payload=
                            xpc_dictionary_get_value(message,"surface");

                        if(name && payload) {

                            IOSurfaceRef surface=
                                IOSurfaceLookupFromXPCObject(payload);

                            if(surface) {

                                uint64_t requestedID=
                                    xpc_dictionary_get_uint64(
                                        message,"surface_id");

                                if(requestedID==IOSurfaceGetID(surface))
                                    ok=inspect(surface,name);

                                CFRelease(surface);
                            }
                        }
                    }

                    xpc_dictionary_set_bool(reply,"ok",ok);

                    xpc_connection_send_message(peer,reply);
                }
            });

            xpc_connection_resume(peer);
        });

        xpc_connection_resume(listener);

        printf("ARM64 PERSISTENT ENGINE READY: %s\n",
               engine.device.name.UTF8String);

        dispatch_main();
    }
}
