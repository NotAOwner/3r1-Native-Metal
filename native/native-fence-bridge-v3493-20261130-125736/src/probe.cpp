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

static bool texture(
    const char *name,
    DXGI_FORMAT format,
    unsigned bpp,
    bool shared
) {
    printf("\n===== %s | %s =====\n",
           name,shared?"SHARED":"BASELINE");

    D3D12_RESOURCE_DESC d={};

    d.Dimension=D3D12_RESOURCE_DIMENSION_TEXTURE2D;
    d.Width=256;
    d.Height=256;
    d.DepthOrArraySize=1;
    d.MipLevels=1;
    d.Format=format;
    d.SampleDesc.Count=1;
    d.Layout=D3D12_TEXTURE_LAYOUT_UNKNOWN;
    d.Flags=D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;

    auto h=heap(D3D12_HEAP_TYPE_DEFAULT);

    ID3D12Resource *original=nullptr;

    HRESULT hr=device->CreateCommittedResource(
        &h,
        shared?D3D12_HEAP_FLAG_SHARED:
               D3D12_HEAP_FLAG_NONE,
        &d,D3D12_RESOURCE_STATE_COMMON,
        nullptr,IID_PPV_ARGS(&original)
    );

    if(!check("CREATE TEXTURE",hr) || !original)
        return false;

    ID3D12Resource *imported=original;
    HANDLE handle=nullptr;

    if(shared) {

        imported=nullptr;

        hr=device->CreateSharedHandle(
            original,nullptr,GENERIC_ALL,
            nullptr,&handle
        );

        if(!check("EXPORT TEXTURE",hr) || !handle) {
            original->Release();
            return false;
        }

        hr=device->OpenSharedHandle(
            handle,IID_PPV_ARGS(&imported)
        );

        if(!check("IMPORT TEXTURE",hr) || !imported) {
            CloseHandle(handle);
            original->Release();
            return false;
        }
    }

    D3D12_PLACED_SUBRESOURCE_FOOTPRINT fp={};

    UINT rows=0;
    UINT64 rowBytes=0,total=0;

    device->GetCopyableFootprints(
        &d,0,1,0,&fp,&rows,&rowBytes,&total
    );

    if(rows!=256 || rowBytes!=256*bpp ||
       total==0 || total>16*1024*1024)
        return false;

    ID3D12Resource *upload=buffer(
        total,D3D12_HEAP_TYPE_UPLOAD,
        D3D12_RESOURCE_STATE_GENERIC_READ
    );

    ID3D12Resource *readback=buffer(
        total,D3D12_HEAP_TYPE_READBACK,
        D3D12_RESOURCE_STATE_COPY_DEST
    );

    if(!upload || !readback)
        return false;

    void *mapped=nullptr;
    D3D12_RANGE noRead={0,0};

    if(FAILED(upload->Map(0,&noRead,&mapped)))
        return false;

    memset(mapped,0,(size_t)total);

    for(UINT y=0;y<256;y++) {

        auto *row=(uint8_t*)mapped+fp.Offset+
                  y*fp.Footprint.RowPitch;

        for(UINT x=0;x<256*bpp;x++)
            row[x]=(uint8_t)(x*13+y*7+19);
    }

    upload->Unmap(0,nullptr);

    ID3D12CommandAllocator *allocator=nullptr;
    ID3D12GraphicsCommandList *list=nullptr;

    if(FAILED(device->CreateCommandAllocator(
        D3D12_COMMAND_LIST_TYPE_DIRECT,
        IID_PPV_ARGS(&allocator))))
        return false;

    if(FAILED(device->CreateCommandList(
        0,D3D12_COMMAND_LIST_TYPE_DIRECT,
        allocator,nullptr,IID_PPV_ARGS(&list))))
        return false;

    D3D12_TEXTURE_COPY_LOCATION src={};
    src.pResource=upload;
    src.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
    src.PlacedFootprint=fp;

    D3D12_TEXTURE_COPY_LOCATION dst={};
    dst.pResource=original;
    dst.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;

    transition(list,original,
        D3D12_RESOURCE_STATE_COMMON,
        D3D12_RESOURCE_STATE_COPY_DEST);

    list->CopyTextureRegion(
        &dst,0,0,0,&src,nullptr
    );

    transition(list,original,
        D3D12_RESOURCE_STATE_COPY_DEST,
        D3D12_RESOURCE_STATE_COMMON);

    // Submit producer without a CPU completion wait.
    if(FAILED(list->Close()))
        return false;

    ID3D12CommandList *producerLists[]={list};

    queue->ExecuteCommandLists(1,producerLists);

    NativeJob job;

    if(!job.begin(name))
        return false;


    auto *producerList=list;
    auto *producerAllocator=allocator;

    list=nullptr;
    allocator=nullptr;

    if(FAILED(device->CreateCommandAllocator(
        D3D12_COMMAND_LIST_TYPE_DIRECT,
        IID_PPV_ARGS(&allocator))))
        return false;

    if(FAILED(device->CreateCommandList(
        0,D3D12_COMMAND_LIST_TYPE_DIRECT,
        allocator,nullptr,IID_PPV_ARGS(&list))))
        return false;


    src={};
    src.pResource=imported;
    src.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;

    dst={};
    dst.pResource=readback;
    dst.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
    dst.PlacedFootprint=fp;

    transition(list,imported,
        D3D12_RESOURCE_STATE_COMMON,
        D3D12_RESOURCE_STATE_COPY_SOURCE);

    list->CopyTextureRegion(
        &dst,0,0,0,&src,nullptr
    );

    transition(list,imported,
        D3D12_RESOURCE_STATE_COPY_SOURCE,
        D3D12_RESOURCE_STATE_COMMON);

    if(!submit(list))
        return false;

    D3D12_RANGE range={0,(SIZE_T)total};

    if(FAILED(readback->Map(0,&range,&mapped)))
        return false;

    UINT64 exact=0;

    for(UINT y=0;y<256;y++) {

        const auto *row=
            (const uint8_t*)mapped+fp.Offset+
            y*fp.Footprint.RowPitch;

        for(UINT x=0;x<256*bpp;x++)
            exact+=row[x]==
                ((x&1)?0x3c:0x00);
    }

    readback->Unmap(0,&noRead);

    UINT64 expected=256ULL*256*bpp;

    printf("N349 FINAL D3D12 EXACT: %s %llu/%llu\n",
           name,
           (unsigned long long)exact,
           (unsigned long long)expected);


    if(!job.finish()) {

        printf("N3493 FINAL WORKER FAILED\n");
        return false;
    }

    producerList->Release();
    producerAllocator->Release();
    list->Release();
    allocator->Release();
    upload->Release();
    readback->Release();

    if(shared) {
        imported->Release();
        CloseHandle(handle);
    }

    original->Release();

    return exact==expected;
}

static bool fence() {

    printf("\n===== SHARED FENCE =====\n");

    ID3D12Fence *a=nullptr;
    ID3D12Fence *b=nullptr;

    HRESULT hr=device->CreateFence(
        0,D3D12_FENCE_FLAG_SHARED,
        IID_PPV_ARGS(&a)
    );

    if(!check("CREATE SHARED FENCE",hr) || !a)
        return false;

    HANDLE handle=nullptr;

    hr=device->CreateSharedHandle(
        a,nullptr,GENERIC_ALL,nullptr,&handle
    );

    if(!check("EXPORT FENCE",hr) || !handle) {
        a->Release();
        return false;
    }

    hr=device->OpenSharedHandle(
        handle,IID_PPV_ARGS(&b)
    );

    if(!check("IMPORT FENCE",hr) || !b) {
        CloseHandle(handle);
        a->Release();
        return false;
    }

    HANDLE event=CreateEventW(
        nullptr,FALSE,FALSE,nullptr
    );

    bool ok=event &&
        SUCCEEDED(queue->Signal(a,37)) &&
        SUCCEEDED(b->SetEventOnCompletion(37,event)) &&
        WaitForSingleObject(event,15000)
            ==WAIT_OBJECT_0 &&
        b->GetCompletedValue()>=37;

    printf("IMPORTED FENCE VALUE: %llu\n",
        (unsigned long long)b->GetCompletedValue());

    if(event) CloseHandle(event);

    b->Release();
    CloseHandle(handle);
    a->Release();

    return ok;
}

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

    bool baseRG=texture(
        "RG16_FLOAT",
        DXGI_FORMAT_R16G16_FLOAT,4,false
    );

    bool baseRGBA=texture(
        "RGBA16_FLOAT",
        DXGI_FORMAT_R16G16B16A16_FLOAT,8,false
    );

    if(!baseRG || !baseRGBA) {
        printf("BASELINE: FAIL\n");
        return 3;
    }

    printf("BASELINE: PASS\n");

    // Inspect the actual native images again,
    // after both D3D12 texture operations.

    if(!start(argv[2],argv[3],argv[4]))
        return 42;

    queue->Release();
    device->Release();

    return 0;



    bool rg=texture(
        "RG16_FLOAT",
        DXGI_FORMAT_R16G16_FLOAT,4,true
    );

    bool rgba=texture(
        "RGBA16_FLOAT",
        DXGI_FORMAT_R16G16B16A16_FLOAT,8,true
    );

    bool f=fence();

    printf("\n===== V34 CAPABILITY SUMMARY =====\n");

    printf("SHARED RG16: %s\n",rg?"PASS":"FAIL");
    printf("SHARED RGBA16: %s\n",rgba?"PASS":"FAIL");
    printf("SHARED FENCE: %s\n",f?"PASS":"FAIL");

    printf("DIRECT SHARING CAPABILITY: %s\n",
        rg && rgba && f?"AVAILABLE":"INCOMPLETE");

    printf("METAL ARM64 IMPORT: NOT TESTED\n");
    printf("LIVE GAMEPLAY: NOT INTEGRATED\n");

    queue->Release();
    device->Release();

    return 0;
}
