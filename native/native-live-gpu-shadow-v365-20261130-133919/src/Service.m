#import "BindingARM.h"
#import <IOSurface/IOSurface.h>
#import <CoreVideo/CoreVideo.h>

#include <xpc/xpc.h>
#include <unistd.h>

static N31Engine *engine;
static NSString *workspace;

static int digit(char c) {

    if(c>='0' && c<='9') return c-'0';
    if(c>='a' && c<='f') return c-'a'+10;

    return -1;
}

static NSData *decodeUser(const char *hex) {

    if(!hex) return nil;

    size_t n=strlen(hex);

    if(n<40 || n>512 || n%8!=0)
        return nil;

    NSMutableData *d=
        [NSMutableData dataWithLength:n/2];

    uint8_t *bytes=d.mutableBytes;

    for(size_t i=0;i<n/2;i++) {

        int a=digit(hex[2*i]);
        int b=digit(hex[2*i+1]);

        if(a<0 || b<0)
            return nil;

        bytes[i]=(uint8_t)((a<<4)|b);
    }

    uint32_t base=0;

    memcpy(&base,bytes+16,4);

    if(base%32 || base/32>2097148)
        return nil;

    return d;
}

static BOOL shadow(xpc_object_t message) {

    @synchronized(engine) {

        uint64_t job=
            xpc_dictionary_get_uint64(message,"job");

        if(job<1 || job>4)
            return NO;

        NSData *userdata=decodeUser(
            xpc_dictionary_get_string(
                message,"userdata"));

        if(!userdata)
            return NO;

        NSMutableArray<id<MTLTexture>> *textures=
            [NSMutableArray array];

        NSMutableSet *ids=[NSMutableSet set];

        for(int i=0;i<4;i++) {

            char key[32],idkey[32];

            snprintf(key,sizeof(key),"surface%d",i);
            snprintf(idkey,sizeof(idkey),"id%d",i);

            xpc_object_t payload=
                xpc_dictionary_get_value(message,key);

            if(!payload)
                return NO;

            IOSurfaceRef ref=
                IOSurfaceLookupFromXPCObject(payload);

            if(!ref)
                return NO;

            BOOL rg=(i==0 || i==2);

            NSUInteger bpp=rg?4:8;

            IOSurfaceID sid=IOSurfaceGetID(ref);

            BOOL valid=
                IOSurfaceGetWidth(ref)==256 &&
                IOSurfaceGetHeight(ref)==256 &&
                IOSurfaceGetBytesPerElement(ref)==bpp &&
                IOSurfaceGetPixelFormat(ref)==
                    (rg?kCVPixelFormatType_TwoComponent16Half:
                        kCVPixelFormatType_64RGBAHalf) &&
                xpc_dictionary_get_uint64(
                    message,idkey)==sid &&
                ![ids containsObject:@(sid)];

            if(!valid) {

                CFRelease(ref);
                return NO;
            }

            [ids addObject:@(sid)];

            MTLTextureDescriptor *d=
                [MTLTextureDescriptor
                    texture2DDescriptorWithPixelFormat:
                        rg?MTLPixelFormatRG16Float:
                           MTLPixelFormatRGBA16Float
                    width:256 height:256 mipmapped:NO];

            d.storageMode=MTLStorageModeShared;

            d.usage=MTLTextureUsageShaderRead |
                    MTLTextureUsageShaderWrite;

            id<MTLTexture> t=
                [engine.device newTextureWithDescriptor:d
                    iosurface:ref plane:0];

            CFRelease(ref);

            if(!t || !t.iosurface ||
                IOSurfaceGetID(t.iosurface)!=sid)
                return NO;

            [textures addObject:t];

            printf("N365 ARM64 LIVE IMPORT job=%llu slot=%d id=%u\n",
                (unsigned long long)job,i,sid);
        }

        NSString *folder=
            [[workspace stringByAppendingPathComponent:@"references"]
                stringByAppendingPathComponent:
                    [NSString stringWithFormat:@"job-%llu",
                        (unsigned long long)job]];

        NSMutableArray<NSData *> *expected=
            [NSMutableArray array];

        NSMutableArray<id<MTLBuffer>> *validation=
            [NSMutableArray array];

        for(int i=2;i<4;i++) {

            NSUInteger bytes=256*256*(i==2?4:8);

            NSData *ref=[NSData dataWithContentsOfFile:
                [folder stringByAppendingPathComponent:
                    [NSString stringWithFormat:@"ref-%d.bin",i]]];

            if(ref.length!=bytes)
                return NO;

            [expected addObject:ref];

            id<MTLBuffer> b=
                [engine.device newBufferWithLength:bytes
                    options:MTLResourceStorageModeShared];

            if(!b)
                return NO;

            [validation addObject:b];
        }

        NSMutableArray *keep=[NSMutableArray array];

        id<MTLCommandBuffer> cmd=[engine begin];

        if(!cmd)
            return NO;

        encodeNative(
            engine,cmd,2,nil,textures,NO,keep,userdata
        );

        id<MTLBlitCommandEncoder> blit=
            [cmd blitCommandEncoder];

        if(!blit)
            return NO;

        for(int i=2;i<4;i++) {

            NSUInteger row=256*(i==2?4:8);

            [blit copyFromTexture:textures[i]
                sourceSlice:0
                sourceLevel:0
                sourceOrigin:MTLOriginMake(0,0,0)
                sourceSize:MTLSizeMake(256,256,1)
                toBuffer:validation[i-2]
                destinationOffset:0
                destinationBytesPerRow:row
                destinationBytesPerImage:row*256];
        }

        [blit endEncoding];

        [engine submit:cmd];

        [cmd waitUntilCompleted];

        if(cmd.status!=MTLCommandBufferStatusCompleted) {

            NSLog(@"N365 NATIVE GPU FAILURE: %@",cmd.error);

            return NO;
        }

        printf("N365 REAL LIVE SHADER COMPLETE job=%llu\n",
            (unsigned long long)job);

        BOOL all=YES;

        for(int i=0;i<2;i++) {

            NSData *ref=expected[i];

            const uint8_t *a=ref.bytes;
            const uint8_t *b=validation[i].contents;

            size_t exact=0;

            for(size_t j=0;j<ref.length;j++)
                exact+=a[j]==b[j];

            printf("N365 LIVE OUTPUT job=%llu slot=%d %zu/%lu\n",
                (unsigned long long)job,
                i+2,exact,(unsigned long)ref.length);

            all=all && exact==ref.length;
        }

        printf("N365 SHADOW %s job=%llu\n",
            all?"PASS":"FAIL",
            (unsigned long long)job);

        fflush(stdout);

        return all;
    }
}

int main(int argc,const char *argv[]) {

    @autoreleasepool {

        if(argc!=3)
            return 1;

        setvbuf(stdout,NULL,_IONBF,0);

        workspace=@(argv[2]);

        engine=[[N31Engine alloc] init];

        if(!engine)
            return 2;

        id<MTLComputePipelineState> p=
            pipeline(engine.device,
                [workspace stringByAppendingPathComponent:
                    @"bin/consumer.metallib"]);

        if(![engine registerPipeline:p identifier:2])
            return 3;

        xpc_connection_t listener=
            xpc_connection_create_mach_service(
                argv[1],
                dispatch_get_main_queue(),
                XPC_CONNECTION_MACH_SERVICE_LISTENER);

        if(!listener)
            return 4;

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

                    if(!reply)
                        return;

                    BOOL ok=
                        xpc_connection_get_euid(peer)==getuid()
                        && shadow(message);

                    xpc_dictionary_set_bool(reply,"ok",ok);

                    xpc_connection_send_message(peer,reply);
                }
            });

            xpc_connection_resume(peer);
        });

        xpc_connection_resume(listener);

        printf("N365 ARM64 LIVE GPU ENGINE READY: %s\n",
               engine.device.name.UTF8String);

        dispatch_main();
    }
}
