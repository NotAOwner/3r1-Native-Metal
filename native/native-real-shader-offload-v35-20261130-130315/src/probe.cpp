#include <vector>
#include <windows.h>
#include <d3d12.h>
#include <dxgi1_4.h>
#include <cstdio>
#include <cstdint>
#include <cstring>

static const char *markerRoot=nullptr;

static bool bridgeHandshake(const char *name) {

    char ready[4096], ack[4096];

    snprintf(ready,sizeof(ready),
        "%s\\ready-%s",markerRoot,name);

    snprintf(ack,sizeof(ack),
        "%s\\ack-%s",markerRoot,name);

    HANDLE h=CreateFileA(
        ready,GENERIC_WRITE,0,nullptr,
        CREATE_NEW,FILE_ATTRIBUTE_NORMAL,nullptr
    );

    if(h==INVALID_HANDLE_VALUE)
        return false;

    CloseHandle(h);

    printf("D3D12 GPU COMPLETE: %s\n",name);

    for(int i=0;i<200;i++) {

        if(GetFileAttributesA(ack)
            !=INVALID_FILE_ATTRIBUTES) {

            printf("ARM64 IMPORT ACK: %s\n",name);
            return true;
        }

        Sleep(100);
    }

    printf("ARM64 IMPORT TIMEOUT: %s\n",name);

    return false;
}


static ID3D12Device *device=nullptr;
static ID3D12CommandQueue *queue=nullptr;
struct NativeJob {

    ID3D12Fence *produced=nullptr;
    ID3D12Fence *consumed=nullptr;

    HANDLE worker=nullptr;

    const char *name=nullptr;

    volatile LONG success=0;

    static DWORD WINAPI run(void *raw) {

        auto *job=static_cast<NativeJob *>(raw);

        HANDLE event=CreateEventW(
            nullptr,FALSE,FALSE,nullptr
        );

        bool ok=event &&
            SUCCEEDED(job->produced->SetEventOnCompletion(
                1,event
            )) &&
            WaitForSingleObject(event,20000)
                ==WAIT_OBJECT_0 &&
            job->produced->GetCompletedValue()==1;

        if(event)
            CloseHandle(event);

        if(ok) {

            printf("N3493 PRODUCER COMPLETE: %s\n",
                   job->name);

            ok=bridgeHandshake(job->name);
        }

        InterlockedExchange(
            &job->success,ok?1:0
        );

        if(!ok)
            printf("N3493 WORKER FAILED: %s\n",
                   job->name);

        // Release the isolated validation queue.
        // Failure still invalidates the experiment.

        HRESULT hr=job->consumed->Signal(1);

        if(FAILED(hr)) {

            InterlockedExchange(&job->success,0);

            printf("N3493 SIGNAL FAILED: %s\n",
                   job->name);

            return 1;
        }

        printf("N3493 CONSUMER SIGNAL: %s\n",
               job->name);

        return ok?0:1;
    }

    bool begin(const char *label) {

        name=label;

        if(FAILED(device->CreateFence(
            0,D3D12_FENCE_FLAG_NONE,
            IID_PPV_ARGS(&produced))))
            return false;

        if(FAILED(device->CreateFence(
            0,D3D12_FENCE_FLAG_NONE,
            IID_PPV_ARGS(&consumed))))
            return false;

        if(FAILED(queue->Signal(produced,1)))
            return false;

        worker=CreateThread(
            nullptr,0,run,this,0,nullptr
        );

        if(!worker)
            return false;

        ULONGLONG start=GetTickCount64();

        HRESULT hr=queue->Wait(consumed,1);

        ULONGLONG elapsed=GetTickCount64()-start;

        UINT64 fenceValue=consumed->GetCompletedValue();

        printf("N3493 QUEUE WAIT API MS: %s %llu\n",
               name,(unsigned long long)elapsed);

        printf("N3493 FENCE VALUE AT RETURN: %s %llu\n",
               name,(unsigned long long)fenceValue);

        if(FAILED(hr))
            return false;

        printf("N3493 CONSUMER WAIT QUEUED: %s\n",
               name);

        return true;
    }

    bool finish() {

        if(!worker ||
           WaitForSingleObject(worker,45000)
                !=WAIT_OBJECT_0)
            return false;

        DWORD status=1;

        return GetExitCodeThread(worker,&status) &&
               status==0 &&
               InterlockedCompareExchange(
                   &success,0,0
               )==1 &&
               consumed->GetCompletedValue()==1;
    }

    ~NativeJob() {

        if(worker) {

            if(WaitForSingleObject(worker,45000)
                !=WAIT_OBJECT_0) {

                printf("N3493 WORKER TIMEOUT\n");

                ExitProcess(94);
            }

            CloseHandle(worker);
        }

        if(produced) produced->Release();
        if(consumed) consumed->Release();
    }
};


static bool check(const char *name,HRESULT hr) {
    printf("%s | HRESULT=0x%08lx | %s\n",
           name,(unsigned long)(uint32_t)hr,
           SUCCEEDED(hr)?"PASS":"FAIL");

    return SUCCEEDED(hr);
}

static D3D12_HEAP_PROPERTIES heap(
    D3D12_HEAP_TYPE type
) {
    D3D12_HEAP_PROPERTIES h={};
    h.Type=type;
    h.CreationNodeMask=1;
    h.VisibleNodeMask=1;
    return h;
}

static ID3D12Resource *buffer(
    UINT64 size,
    D3D12_HEAP_TYPE type,
    D3D12_RESOURCE_STATES state
) {
    D3D12_RESOURCE_DESC d={};

    d.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;
    d.Width=size;
    d.Height=1;
    d.DepthOrArraySize=1;
    d.MipLevels=1;
    d.SampleDesc.Count=1;
    d.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;

    auto h=heap(type);

    ID3D12Resource *r=nullptr;

    if(FAILED(device->CreateCommittedResource(
        &h,D3D12_HEAP_FLAG_NONE,&d,state,
        nullptr,IID_PPV_ARGS(&r))))
        return nullptr;

    return r;
}

static bool submit(ID3D12GraphicsCommandList *list) {

    if(FAILED(list->Close()))
        return false;

    ID3D12CommandList *lists[]={list};

    queue->ExecuteCommandLists(1,lists);

    ID3D12Fence *f=nullptr;

    if(FAILED(device->CreateFence(
        0,D3D12_FENCE_FLAG_NONE,
        IID_PPV_ARGS(&f))))
        return false;

    HANDLE event=CreateEventW(
        nullptr,FALSE,FALSE,nullptr
    );

    if(!event) {
        f->Release();
        return false;
    }

    bool ok=SUCCEEDED(queue->Signal(f,1))
        && SUCCEEDED(
            f->SetEventOnCompletion(1,event)
        )
        && WaitForSingleObject(
            event,60000
        )==WAIT_OBJECT_0
        && f->GetCompletedValue()>=1
        && SUCCEEDED(device->GetDeviceRemovedReason());

    CloseHandle(event);
    f->Release();

    return ok;
}

static void transition(
    ID3D12GraphicsCommandList *list,
    ID3D12Resource *resource,
    D3D12_RESOURCE_STATES before,
    D3D12_RESOURCE_STATES after
) {
    D3D12_RESOURCE_BARRIER b={};

    b.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;
    b.Transition.pResource=resource;

    b.Transition.Subresource=
        D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;

    b.Transition.StateBefore=before;
    b.Transition.StateAfter=after;

    list->ResourceBarrier(1,&b);
}


#include "Replay.inc"

int main(int argc,char **argv) {
    
    if(argc!=5) return 2;

    setvbuf(stdout,nullptr,_IONBF,0);

    HMODULE bridge=LoadLibraryW(L"n34bridge.dll");

    if(!bridge) {

        printf("N344 DLL LOAD FAILED: %lu\n",
               (unsigned long)GetLastError());

        return 40;
    }

    printf("N344 PE MODULE: LOADED\n");

    using Start=BOOL (WINAPI *)(
        const char *,const char *,const char *
    );

    auto start=reinterpret_cast<Start>(
        GetProcAddress(bridge,"N34Start")
    );

    if(!start ||
       !start(argv[2],argv[3],argv[4])) {

        printf("N344 BOOTSTRAP: FAIL\n");

        return 41;
    }

    printf("N344 BOOTSTRAP: PASS\n");
    markerRoot=argv[1];



    setvbuf(stdout,nullptr,_IONBF,0);

    HMODULE module=LoadLibraryW(L"d3d12.dll");

    if(!module) return 2;

    auto create=reinterpret_cast<
        decltype(&D3D12CreateDevice)
    >(GetProcAddress(module,"D3D12CreateDevice"));

    if(!create) return 2;

    HRESULT hr=create(
        nullptr,D3D_FEATURE_LEVEL_11_0,
        IID_PPV_ARGS(&device)
    );

    if(!check("D3D12 DEVICE",hr) || !device)
        return 2;

    D3D12_COMMAND_QUEUE_DESC q={};
    q.Type=D3D12_COMMAND_LIST_TYPE_DIRECT;

    if(!check("D3D12 QUEUE",
        device->CreateCommandQueue(
            &q,IID_PPV_ARGS(&queue)
        )))
        return 2;


    bool ok=runReplay();

    printf("N35 REPLAY: %s\n",ok?"PASS":"FAIL");

    queue->Release();
    device->Release();

    return ok?0:3;
}
