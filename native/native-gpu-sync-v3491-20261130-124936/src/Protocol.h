#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <IOSurface/IOSurface.h>
#import <IOSurface/IOSurfaceObjC.h>

@protocol N349Protocol

- (void)scheduleSurface:(IOSurface *)surface
                   name:(NSString *)name
                  event:(MTLSharedEventHandle *)event
                  reply:(void (^)(BOOL))reply;

@end

static NSXPCInterface *interface349(void) {

    NSXPCInterface *i=
        [NSXPCInterface interfaceWithProtocol:
            @protocol(N349Protocol)];

    SEL sel=@selector(scheduleSurface:name:event:reply:);

    [i setClasses:[NSSet setWithObject:[IOSurface class]]
        forSelector:sel argumentIndex:0 ofReply:NO];

    [i setClasses:
        [NSSet setWithObject:[MTLSharedEventHandle class]]
        forSelector:sel argumentIndex:2 ofReply:NO];

    return i;
}
