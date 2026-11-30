#import "Protocol.h"
#include <unistd.h>
#include <stdint.h>
#include <stdio.h>

@interface N34Service : NSObject
    <N34Protocol,NSXPCListenerDelegate>
@end

@implementation N34Service

- (BOOL)listener:(NSXPCListener *)listener
    shouldAcceptNewConnection:(NSXPCConnection *)connection {

    if(connection.effectiveUserIdentifier!=getuid())
        return NO;

    connection.exportedInterface=interface34();
    connection.exportedObject=self;

    [connection resume];

    return YES;
}

- (void)inspect:(MTLSharedTextureHandle *)handle
           name:(NSString *)name
          reply:(void (^)(BOOL))reply {

    @autoreleasepool {

        BOOL rg=[name isEqualToString:@"RG16_FLOAT"];
        BOOL rgba=[name isEqualToString:@"RGBA16_FLOAT"];

        if(!rg && !rgba) {
            reply(NO);
            return;
        }

        NSUInteger bpp=rg?4:8;

        MTLPixelFormat format=rg?
            MTLPixelFormatRG16Float:
            MTLPixelFormatRGBA16Float;

        id<MTLDevice> device=MTLCreateSystemDefaultDevice();

        if(!device ||
            handle.device.registryID!=device.registryID) {
            reply(NO);
            return;
        }

        id<MTLTexture> texture=
            [device newSharedTextureWithHandle:handle];

        if(!texture || texture.width!=256 ||
            texture.height!=256 ||
            texture.pixelFormat!=format ||
            texture.sampleCount!=1) {

            printf("ARM64 IMPORT FAILED: %s\n",
                   name.UTF8String);

            reply(NO);
            return;
        }

        NSUInteger row=256*bpp;
        NSUInteger total=row*256;

        id<MTLBuffer> data=
            [device newBufferWithLength:total
                options:MTLResourceStorageModeShared];

        id<MTLCommandQueue> queue=[device newCommandQueue];

        id<MTLCommandBuffer> cmd=[queue commandBuffer];

        id<MTLBlitCommandEncoder> blit=
            [cmd blitCommandEncoder];

        if(!data || !queue || !cmd || !blit) {
            reply(NO);
            return;
        }

        [blit copyFromTexture:texture
            sourceSlice:0
            sourceLevel:0
            sourceOrigin:MTLOriginMake(0,0,0)
            sourceSize:MTLSizeMake(256,256,1)
            toBuffer:data
            destinationOffset:0
            destinationBytesPerRow:row
            destinationBytesPerImage:total];

        [blit endEncoding];

        [cmd commit];
        [cmd waitUntilCompleted];

        if(cmd.status!=MTLCommandBufferStatusCompleted) {
            NSLog(@"GPU ERROR: %@",cmd.error);
            reply(NO);
            return;
        }

        const uint8_t *bytes=data.contents;

        NSUInteger exact=0;

        for(NSUInteger y=0;y<256;y++) {

            for(NSUInteger x=0;x<row;x++) {

                uint8_t expected=
                    (uint8_t)(x*13+y*7+19);

                exact+=bytes[y*row+x]==expected;
            }
        }

        printf("ARM64 BYTE EXACT: %s %lu/%lu\n",
               name.UTF8String,
               (unsigned long)exact,
               (unsigned long)total);

        fflush(stdout);

        reply(exact==total);
    }
}

@end

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=2) return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        N34Service *service=[N34Service new];

        NSXPCListener *listener=
            [[NSXPCListener alloc]
                initWithMachServiceName:@(argv[1])];

        listener.delegate=service;

        [listener resume];

        printf("ARM64 ALLOCATION SERVICE READY\n");

        [[NSRunLoop currentRunLoop] run];
    }

    return 0;
}
