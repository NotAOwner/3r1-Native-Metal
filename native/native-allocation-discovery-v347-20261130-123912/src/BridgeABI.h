#ifndef N344_ABI_H
#define N344_ABI_H

#include <stdint.h>

typedef struct {
    const char *library;
    const char *markers;
    const char *service;
    uint64_t result;
} BridgeArgs;

#define N344_MAGIC UINT64_C(0x334d4554414c)

#endif
