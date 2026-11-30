struct ReplayTexture {

    ID3D12Resource *texture=nullptr;
    ID3D12Resource *upload=nullptr;
    ID3D12Resource *readback=nullptr;

    D3D12_PLACED_SUBRESOURCE_FOOTPRINT fp={};

    UINT64 total=0;

    unsigned bpp=0;
};

static bool loadFile(
    const char *kind,
    unsigned index,
    size_t bytes,
    std::vector<uint8_t> &out
) {

    char path[4096];

    snprintf(path,sizeof(path),
        "%s\\%s-%u.bin",
        markerRoot,kind,index);

    FILE *f=fopen(path,"rb");

    if(!f)
        return false;

    out.resize(bytes);

    bool ok=fread(out.data(),1,bytes,f)==bytes &&
            fgetc(f)==EOF;

    fclose(f);

    return ok;
}

static bool createTexture(
    ReplayTexture &t,
    unsigned index
) {

    bool rg=(index==0 || index==2);

    t.bpp=rg?4:8;

    D3D12_RESOURCE_DESC d={};

    d.Dimension=D3D12_RESOURCE_DIMENSION_TEXTURE2D;
    d.Width=256;
    d.Height=256;
    d.DepthOrArraySize=1;
    d.MipLevels=1;

    d.Format=rg?
        DXGI_FORMAT_R16G16_FLOAT:
        DXGI_FORMAT_R16G16B16A16_FLOAT;

    d.SampleDesc.Count=1;
    d.Layout=D3D12_TEXTURE_LAYOUT_UNKNOWN;

    d.Flags=D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;

    auto h=heap(D3D12_HEAP_TYPE_DEFAULT);

    if(FAILED(device->CreateCommittedResource(
        &h,D3D12_HEAP_FLAG_NONE,&d,
        D3D12_RESOURCE_STATE_COMMON,
        nullptr,IID_PPV_ARGS(&t.texture))))
        return false;

    UINT rows=0;
    UINT64 rowBytes=0;

    device->GetCopyableFootprints(
        &d,0,1,0,&t.fp,
        &rows,&rowBytes,&t.total);

    if(rows!=256 || rowBytes!=256*t.bpp ||
       !t.total || t.total>16*1024*1024)
        return false;

    t.upload=buffer(
        t.total,D3D12_HEAP_TYPE_UPLOAD,
        D3D12_RESOURCE_STATE_GENERIC_READ);

    t.readback=buffer(
        t.total,D3D12_HEAP_TYPE_READBACK,
        D3D12_RESOURCE_STATE_COPY_DEST);

    if(!t.upload || !t.readback)
        return false;

    std::vector<uint8_t> input;

    if(!loadFile(
        "input",index,
        256ULL*256*t.bpp,input))
        return false;

    void *mapped=nullptr;

    D3D12_RANGE noRead={0,0};

    if(FAILED(t.upload->Map(
        0,&noRead,&mapped)))
        return false;

    memset(mapped,0,(size_t)t.total);

    for(unsigned y=0;y<256;y++) {

        memcpy(
            (uint8_t*)mapped+t.fp.Offset+
                y*t.fp.Footprint.RowPitch,
            input.data()+y*256*t.bpp,
            256*t.bpp);
    }

    t.upload->Unmap(0,nullptr);

    return true;
}

static void uploadTexture(
    ID3D12GraphicsCommandList *list,
    ReplayTexture &t
) {

    D3D12_TEXTURE_COPY_LOCATION src={};
    D3D12_TEXTURE_COPY_LOCATION dst={};

    src.pResource=t.upload;
    src.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
    src.PlacedFootprint=t.fp;

    dst.pResource=t.texture;
    dst.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;

    transition(list,t.texture,
        D3D12_RESOURCE_STATE_COMMON,
        D3D12_RESOURCE_STATE_COPY_DEST);

    list->CopyTextureRegion(
        &dst,0,0,0,&src,nullptr);

    transition(list,t.texture,
        D3D12_RESOURCE_STATE_COPY_DEST,
        D3D12_RESOURCE_STATE_COMMON);
}

static void readTexture(
    ID3D12GraphicsCommandList *list,
    ReplayTexture &t
) {

    D3D12_TEXTURE_COPY_LOCATION src={};
    D3D12_TEXTURE_COPY_LOCATION dst={};

    src.pResource=t.texture;
    src.Type=D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX;

    dst.pResource=t.readback;
    dst.Type=D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT;
    dst.PlacedFootprint=t.fp;

    transition(list,t.texture,
        D3D12_RESOURCE_STATE_COMMON,
        D3D12_RESOURCE_STATE_COPY_SOURCE);

    list->CopyTextureRegion(
        &dst,0,0,0,&src,nullptr);

    transition(list,t.texture,
        D3D12_RESOURCE_STATE_COPY_SOURCE,
        D3D12_RESOURCE_STATE_COMMON);
}

static bool makeList(
    ID3D12CommandAllocator **allocator,
    ID3D12GraphicsCommandList **list
) {

    return SUCCEEDED(device->CreateCommandAllocator(
        D3D12_COMMAND_LIST_TYPE_DIRECT,
        IID_PPV_ARGS(allocator))) &&

        SUCCEEDED(device->CreateCommandList(
            0,D3D12_COMMAND_LIST_TYPE_DIRECT,
            *allocator,nullptr,
            IID_PPV_ARGS(list)));
}

static bool runReplay() {

    ReplayTexture textures[4];

    // Keep the exact allocation order used by the adapter.

    for(unsigned i=0;i<4;i++) {

        if(!createTexture(textures[i],i)) {

            printf("N35 TEXTURE SETUP FAILED: %u\n",i);
            return false;
        }
    }

    ID3D12CommandAllocator *producerAllocator=nullptr;
    ID3D12CommandAllocator *consumerAllocator=nullptr;

    ID3D12GraphicsCommandList *producer=nullptr;
    ID3D12GraphicsCommandList *consumer=nullptr;

    if(!makeList(&producerAllocator,&producer) ||
       !makeList(&consumerAllocator,&consumer))
        return false;

    for(auto &t:textures)
        uploadTexture(producer,t);

    if(FAILED(producer->Close()))
        return false;

    ID3D12CommandList *lists[]={producer};

    queue->ExecuteCommandLists(1,lists);

    NativeJob job;

    if(!job.begin("batch"))
        return false;

    for(auto &t:textures)
        readTexture(consumer,t);

    // Final validation wait only on the calling thread.

    if(!submit(consumer) || !job.finish())
        return false;

    bool allExact=true;

    for(unsigned i=0;i<4;i++) {

        auto &t=textures[i];

        size_t bytes=256ULL*256*t.bpp;

        std::vector<uint8_t> expected;

        if(!loadFile("expected",i,bytes,expected))
            return false;

        void *mapped=nullptr;

        D3D12_RANGE range={0,(SIZE_T)t.total};

        if(FAILED(t.readback->Map(
            0,&range,&mapped)))
            return false;

        size_t exact=0;

        for(unsigned y=0;y<256;y++) {

            const auto *row=
                (const uint8_t*)mapped+t.fp.Offset+
                y*t.fp.Footprint.RowPitch;

            for(unsigned x=0;x<256*t.bpp;x++) {

                exact+=row[x]==
                    expected[y*256*t.bpp+x];
            }
        }

        D3D12_RANGE noWrite={0,0};

        t.readback->Unmap(0,&noWrite);

        printf("N35 D3D12 SLOT EXACT: %u %llu/%llu\n",
            i,
            (unsigned long long)exact,
            (unsigned long long)bytes);

        allExact=allExact && exact==bytes;
    }

    producer->Release();
    consumer->Release();

    producerAllocator->Release();
    consumerAllocator->Release();

    for(auto &t:textures) {

        t.upload->Release();
        t.readback->Release();
        t.texture->Release();
    }

    return allExact;
}
