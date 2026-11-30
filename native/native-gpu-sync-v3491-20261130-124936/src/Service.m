#import "NativeEngine.h"
#import "Protocol.h"
#include <unistd.h>
#include <stdint.h>
#include <stdio.h>

static N31Engine *engine;

@interface NativeService : NSObject
    <N349Protocol,NSXPCListenerDelegate>
@end

@implementation NativeService

- (BOOL)listener:(NSXPCListener *)listener
    shouldAcceptNewConnection:(NSXPCConnection *)connection {

    if(connection.effectiveUserIdentifier!=getuid())
        return NO;

    connection.exportedInterface=interface349();
    connection.exportedObject=self;

    [connection resume];

    return YES;
}

- (void)scheduleSurface:(IOSurface *)surface
                   name:(NSString *)name
                  event:(MTLSharedEventHandle *)handle
                  reply:(void (^)(BOOL))reply {

    @synchronized(self) {

        BOOL rg=[name isEqualToString:@"RG16_FLOAT"];
        BOOL rgba=[name isEqualToString:@"RGBA16_FLOAT"];

        if(!rg && !rgba) {
            reply(NO);
            return;
        }

        IOSurfaceRef ref=(__bridge IOSurfaceRef)surface;

        NSUInteger bpp=rg?4:8;
        NSUInteger row=256*bpp;
        NSUInteger total=row*256;

        if(IOSurfaceGetWidth(ref)!=256 ||
           IOSurfaceGetHeight(ref)!=256 ||
           IOSurfaceGetBytesPerElement(ref)!=bpp) {

            reply(NO);
            return;
        }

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
                iosurface:ref plane:0];

        id<MTLSharedEvent> event=
            [engine.device newSharedEventWithHandle:handle];

        id<MTLBuffer> validation=
            [engine.device newBufferWithLength:total
                options:MTLResourceStorageModeShared];

        id<MTLCommandBuffer> cmd=[engine begin];

        if(!texture || !event || !validation || !cmd) {

            reply(NO);
            return;
        }

        // Wait on the D3DMetal GPU, not its CPU.

        [cmd encodeWaitForEvent:event value:1];

        // Capture input for validation only.
        // The CPU reads it after GPU completion.

        id<MTLBlitCommandEncoder> blit=
            [cmd blitCommandEncoder];

        if(!blit) {
            reply(NO);
            return;
        }

        [blit copyFromTexture:texture
            sourceSlice:0
            sourceLevel:0
            sourceOrigin:MTLOriginMake(0,0,0)
            sourceSize:MTLSizeMake(256,256,1)
            toBuffer:validation
            destinationOffset:0
            destinationBytesPerRow:row
            destinationBytesPerImage:total];

        [blit endEncoding];

        BOOL encoded=[engine encode:cmd
            pipeline:1
            groups:MTLSizeMake(32,32,1)
            threads:MTLSizeMake(8,8,1)
            bind:^(id<MTLComputeCommandEncoder> e) {

                [e setTexture:texture atIndex:0];
            }];

        if(!encoded) {

            reply(NO);
            return;
        }

        [cmd encodeSignalEvent:event value:2];

        [cmd addCompletedHandler:
            ^(id<MTLCommandBuffer> completed) {

                if(completed.status!=
                    MTLCommandBufferStatusCompleted) {

                    NSLog(@"N349 NATIVE GPU ERROR: %@",
                          completed.error);

                    event.signaledValue=2;
                    return;
                }

                const uint8_t *data=validation.contents;

                NSUInteger exact=0;

                for(NSUInteger y=0;y<256;y++) {

                    for(NSUInteger x=0;x<row;x++) {

                        exact+=data[y*row+x]==
                            (uint8_t)(x*13+y*7+19);
                    }
                }

                printf("N349 ARM64 INPUT EXACT: %s %lu/%lu\n",
                    name.UTF8String,
                    (unsigned long)exact,
                    (unsigned long)total);

                printf("N349 ARM64 GPU COMPLETE: %s\n",
                    name.UTF8String);

                fflush(stdout);
        }];

        [engine submit:cmd];

        printf("N349 ARM64 QUEUED: %s\n",
               name.UTF8String);

        fflush(stdout);

        // Reply immediately after submission.
        // No waitUntilCompleted here.

        reply(YES);
    }
}

@end

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=2)
            return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        engine=[[N31Engine alloc] init];

        if(!engine)
            return 2;

        NSString *source=
            @"#include <metal_stdlib>\n"
             "using namespace metal;\n"
             "kernel void replace_texture("
             "texture2d<half,access::write> t [[texture(0)]],"
             "uint2 p [[thread_position_in_grid]]) {"
             "t.write(half4(half(1.0)),p); }\n";

        NSError *error=nil;

        id<MTLLibrary> lib=
            [engine.device newLibraryWithSource:source
                options:nil error:&error];

        if(!lib) {
            NSLog(@"%@",error);
            return 3;
        }

        id<MTLFunction> fn=
            [lib newFunctionWithName:@"replace_texture"];

        if(!fn)
            return 4;

        id<MTLComputePipelineState> p=
            [engine.device newComputePipelineStateWithFunction:fn
                error:&error];

        if(!p || ![engine registerPipeline:p identifier:1])
            return 5;

        NativeService *service=[NativeService new];

        NSXPCListener *listener=
            [[NSXPCListener alloc]
                initWithMachServiceName:@(argv[1])];

        listener.delegate=service;

        [listener resume];

        printf("N349 ARM64 GPU SERVICE READY\n");

        [[NSRunLoop currentRunLoop] run];
    }

    return 0;
}
