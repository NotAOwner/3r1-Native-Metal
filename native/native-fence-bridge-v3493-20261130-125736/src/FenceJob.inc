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
