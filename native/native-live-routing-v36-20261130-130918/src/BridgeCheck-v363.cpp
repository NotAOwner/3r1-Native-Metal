#include <windows.h>
#include <stdint.h>
#include <stdio.h>

using Query=LONG(WINAPI*)(
    HANDLE,
    const void*,
    int,
    void*,
    SIZE_T,
    SIZE_T*
);

int main() {

    setvbuf(stdout,nullptr,_IONBF,0);

    HMODULE module=LoadLibraryW(L"n34bridge.dll");

    if(!module) {

        printf("N363 DLL LOAD FAILED: %lu\n",
               GetLastError());

        return 40;
    }

    printf("N363 PE MODULE: LOADED\n");

    wchar_t location[4096]={};

    GetModuleFileNameW(
        module,location,4096
    );

    wprintf(
        L"N363 MODULE PATH: %ls\n",
        location
    );

    FARPROC start=GetProcAddress(
        module,"N34Start"
    );

    if(!start) {

        printf("N363 EXPORT FAILED: %lu\n",
               GetLastError());

        return 41;
    }

    printf("N363 N34START EXPORT: FOUND\n");

    HMODULE nt=GetModuleHandleW(L"ntdll.dll");

    if(!nt)
        return 42;

    auto query=reinterpret_cast<Query>(
        GetProcAddress(nt,"NtQueryVirtualMemory")
    );

    if(!query)
        return 43;

    FARPROC dispatch=GetProcAddress(
        nt,"__wine_unix_call_dispatcher"
    );

    if(!dispatch)
        return 44;

    printf("N363 UNIX DISPATCHER: FOUND\n");

    uint64_t handle=0;

    LONG status=query(
        GetCurrentProcess(),
        module,
        1000,
        &handle,
        sizeof(handle),
        nullptr
    );

    printf("N363 UNIX HANDLE STATUS: 0x%08lx\n",
           (unsigned long)(uint32_t)status);

    if(status!=0 || !handle)
        return 45;

    printf("N363 PE UNIX BRIDGE: PASS\n");

    return 0;
}
