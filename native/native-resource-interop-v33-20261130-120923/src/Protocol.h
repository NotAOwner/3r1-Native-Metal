#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <unistd.h>

@protocol N33Protocol

- (void)consume:(int)pair
           rgba:(MTLSharedTextureHandle *)rgba
             rg:(MTLSharedTextureHandle *)rg
          event:(MTLSharedEventHandle *)event
          reply:(void (^)(BOOL, NSString *))reply;

@end

static NSXPCInterface *interface33(void) {

    NSXPCInterface *iface =
        [NSXPCInterface interfaceWithProtocol:
            @protocol(N33Protocol)];

    SEL method=@selector(consume:rgba:rg:event:reply:);

    NSSet *textures=[NSSet setWithObject:
        [MTLSharedTextureHandle class]];

    NSSet *events=[NSSet setWithObject:
        [MTLSharedEventHandle class]];

    [iface setClasses:textures
          forSelector:method
        argumentIndex:1 ofReply:NO];

    [iface setClasses:textures
          forSelector:method
        argumentIndex:2 ofReply:NO];

    [iface setClasses:events
          forSelector:method
        argumentIndex:3 ofReply:NO];

    return iface;
}

static void copyTexture33(
    id<MTLBlitCommandEncoder> blit,
    id<MTLTexture> source,
    id<MTLTexture> destination
) {
    [blit copyFromTexture:source
              sourceSlice:0
              sourceLevel:0
             sourceOrigin:MTLOriginMake(0,0,0)
               sourceSize:MTLSizeMake(256,256,1)
                toTexture:destination
         destinationSlice:0
         destinationLevel:0
        destinationOrigin:MTLOriginMake(0,0,0)];
}
