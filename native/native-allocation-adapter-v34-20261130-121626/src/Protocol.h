#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

@protocol N34Protocol

- (void)inspect:(MTLSharedTextureHandle *)handle
           name:(NSString *)name
          reply:(void (^)(BOOL))reply;

@end

static NSXPCInterface *interface34(void) {

    NSXPCInterface *iface=
        [NSXPCInterface interfaceWithProtocol:
            @protocol(N34Protocol)];

    [iface setClasses:
        [NSSet setWithObject:[MTLSharedTextureHandle class]]
        forSelector:@selector(inspect:name:reply:)
        argumentIndex:0
        ofReply:NO];

    return iface;
}
