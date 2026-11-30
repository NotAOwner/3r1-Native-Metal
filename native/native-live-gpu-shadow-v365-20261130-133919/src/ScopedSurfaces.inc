#include <stdint.h>
#include <pthread.h>

typedef struct {
    IOSurfaceRef surfaces[4];
} NativeBatch;

static NativeBatch registry[5];

static pthread_mutex_t registryLock=
    PTHREAD_MUTEX_INITIALIZER;

static __thread unsigned tagJob=0;
static __thread unsigned tagSlot=0;
static __thread BOOL tagMade=NO;

static void sendSurface(
    IOSurfaceRef surface,
    NSString *name
) {

    if(!tagJob || tagJob>4 || tagSlot>3)
        return;

    pthread_mutex_lock(&registryLock);

    IOSurfaceRef *entry=
        &registry[tagJob].surfaces[tagSlot];

    if(!*entry) {

        *entry=(IOSurfaceRef)CFRetain(surface);

        tagMade=YES;

        fprintf(stderr,
            "N365 SHARED STAGING job=%u slot=%u id=%u\n",
            tagJob,tagSlot,IOSurfaceGetID(surface));

        fflush(stderr);
    }

    pthread_mutex_unlock(&registryLock);
}

static void releaseBatch(NativeBatch batch) {

    for(int i=0;i<4;i++)
        if(batch.surfaces[i])
            CFRelease(batch.surfaces[i]);
}

static NativeBatch takeBatch(unsigned job) {

    NativeBatch result={0};

    pthread_mutex_lock(&registryLock);

    if(job>=1 && job<=4) {

        result=registry[job];

        memset(&registry[job],0,sizeof(NativeBatch));
    }

    pthread_mutex_unlock(&registryLock);

    return result;
}
