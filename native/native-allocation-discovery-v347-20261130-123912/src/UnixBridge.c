#include "BridgeABI.h"
#include <stdio.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <unistd.h>

_Static_assert(sizeof(BridgeArgs)==32,"Bridge ABI");

static void *adapter=NULL;

static int32_t initialize(void *raw) {

    BridgeArgs *a=raw;

    if(!a || !a->library ||
       !a->markers || !a->service)
        return (int32_t)0xc000000d;

    a->result=0;

    fprintf(stderr,
        "N344 UNIX ENTRY: pid=%d\n",
        getpid());

    fflush(stderr);

    if(setenv("N34_MARKERS",a->markers,1) ||
       setenv("N34_SERVICE",a->service,1))
        return (int32_t)0xc0000001;

    if(!adapter) {

        adapter=dlopen(a->library,
            RTLD_NOW | RTLD_LOCAL);

        if(!adapter) {

            fprintf(stderr,
                "N344 DLOPEN FAILED: %s\n",
                dlerror());

            fflush(stderr);

            return (int32_t)0xc0000135;
        }
    }


    void (*snapshot)(void)=
        (void (*)(void))dlsym(
            adapter,"n347_snapshot"
        );

    if(snapshot)
        snapshot();

    a->result=N344_MAGIC;

    fprintf(stderr,
        "N344 ADAPTER DLOPEN: PASS\n");

    fflush(stderr);

    return 0;
}

typedef int32_t (*UnixEntry)(void *);

__attribute__((visibility("default")))
const UnixEntry __wine_unix_call_funcs[]={
    initialize
};
