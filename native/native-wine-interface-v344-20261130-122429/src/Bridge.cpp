#include <windows.h>
#include <cstdio>
#include "BridgeABI.h"

static_assert(sizeof(BridgeArgs)==32,"Bridge ABI");

using Query=LONG (WINAPI *)(
    HANDLE,const void *,int,
    void *,SIZE_T,SIZE_T *
);

using Dispatch=LONG (WINAPI *)(
    uint64_t,unsigned,void *
);

extern "C" __declspec(dllexport)
BOOL WINAPI N34Start(
    const char *library,
    const char *markers,
    const char *service
) {

    HMODULE self=GetModuleHandleW(L"n34bridge.dll");

    HMODULE nt=GetModuleHandleW(L"ntdll.dll");

    if(!self || !nt)
        return FALSE;

    auto query=reinterpret_cast<Query>(
        GetProcAddress(nt,"NtQueryVirtualMemory")
    );

    auto dispatcher=reinterpret_cast<Dispatch *>(
        GetProcAddress(nt,
            "__wine_unix_call_dispatcher")
    );

    printf("N344 QUERY EXPORT: %s\n",
           query?"FOUND":"MISSING");

    printf("N344 DISPATCHER EXPORT: %s\n",
           dispatcher?"FOUND":"MISSING");

    if(!query || !dispatcher || !*dispatcher)
        return FALSE;

    uint64_t handle=0;

    LONG status=query(
        GetCurrentProcess(),
        self,1000,
        &handle,sizeof(handle),nullptr
    );

    printf("N344 UNIX HANDLE STATUS: 0x%08lx\n",
           (unsigned long)(uint32_t)status);

    if(status!=0 || !handle)
        return FALSE;

    BridgeArgs a={
        library,markers,service,0
    };

    status=(*dispatcher)(handle,0,&a);

    printf("N344 UNIX CALL STATUS: 0x%08lx\n",
           (unsigned long)(uint32_t)status);

    if(status!=0 || a.result!=N344_MAGIC)
        return FALSE;

    printf("N344 PE TO UNIX: PASS\n");

    return TRUE;
}
