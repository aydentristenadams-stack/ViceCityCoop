// Included by the generated GTA VI profile, inside shvi's private namespace.
namespace coop_phone_bridge {

using Microsoft::WRL::ComPtr;
constexpr std::uintptr_t kGetAppManager = 0x04EC8B50;
constexpr std::uintptr_t kAppManagerPointer = 0x0999ABD8;
constexpr UINT kPhoneWidth = 512;
constexpr UINT kPhoneHeight = 1024;
constexpr DXGI_FORMAT kPhoneFormat = DXGI_FORMAT_R8G8B8A8_UNORM_SRGB;

std::atomic<std::uintptr_t> imageBase{0};
std::atomic<bool> requested{false};
std::atomic<std::uint64_t> drawnAt{0};

bool VerifyAppManager(std::uintptr_t base, std::size_t size) {
    constexpr unsigned char signature[]{0x48, 0x8B, 0x05, 0x81, 0x20, 0xAD, 0x04, 0xC3};
    if (!base || size < kAppManagerPointer + sizeof(std::uintptr_t)) return false;
    __try {
        return std::memcmp(reinterpret_cast<const void*>(base + kGetAppManager), signature, sizeof(signature)) == 0;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return false;
    }
}

bool IsPhoneOpen(std::uintptr_t base) {
    if (!base) return false;
    __try {
        const auto manager = *reinterpret_cast<const std::uintptr_t*>(base + kAppManagerPointer);
        if (!manager) return false;
        const auto apps = *reinterpret_cast<const std::uintptr_t*>(manager + 0x20);
        const auto count = *reinterpret_cast<const std::uint16_t*>(manager + 0x28);
        if (!apps || count > 512) return false;
        for (unsigned i = 0; i < count; ++i) {
            const auto entry = apps + i * 16;
            if (*reinterpret_cast<const std::uint32_t*>(entry) != 0xC44A10D7u) continue;
            const auto app = *reinterpret_cast<const std::uintptr_t*>(entry + 8);
            return app && *reinterpret_cast<const std::uint8_t*>(app + 0x3A) == 2;
        }
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return false;
    }
    return false;
}

bool IsFresh(std::uint64_t time, std::uint64_t now) {
    return time && now - time < coop_phone::kCaptureLifetimeMs;
}

std::int32_t State() {
    if (!IsPhoneOpen(imageBase.load())) return 0;
    return coop_phone::kOpen |
        (requested.load() && IsFresh(drawnAt.load(), GetTickCount64()) ? coop_phone::kFreshCapture : 0);
}

template <unsigned Slot, typename Fn>
class MethodHook {
public:
    // Install and Disable run under graphicsMutex. Trampolines stay valid for
    // calls that entered a detour before DisableHook restored the entry point.
    bool Install(void* object, Fn detour) {
        void* target = Target(object);
        const auto i = count_.load(std::memory_order_relaxed);
        for (std::size_t j = 0; j < i; ++j)
            if (entries_[j].target == target) return entries_[j].enabled;
        if (i == entries_.size()) return false;
        void* original = nullptr;
        if (MH_CreateHook(target, reinterpret_cast<void*>(detour), &original) != MH_OK) return false;
        entries_[i] = {target, reinterpret_cast<Fn>(original), false};
        count_.store(i + 1, std::memory_order_release);
        entries_[i].enabled = MH_EnableHook(target) == MH_OK;
        return entries_[i].enabled;
    }

    Fn Original(void* object) const { return Find(Target(object)); }

    void Disable() const {
        for (std::size_t i = 0; i < count_.load(std::memory_order_acquire); ++i)
            MH_QueueDisableHook(entries_[i].target);
    }

private:
    static void* Target(void* object) { return (*reinterpret_cast<void***>(object))[Slot]; }

    Fn Find(void* target) const {
        const auto count = count_.load(std::memory_order_acquire);
        for (std::size_t i = 0; i < count; ++i)
            if (entries_[i].target == target) return entries_[i].original;
        return nullptr;
    }

    struct Entry { void* target; Fn original; bool enabled; };
    std::array<Entry, 8> entries_{};
    std::atomic<std::size_t> count_{0};
};

using CreateRtvFn = void (STDMETHODCALLTYPE*)(ID3D12Device*, ID3D12Resource*,
    const D3D12_RENDER_TARGET_VIEW_DESC*, D3D12_CPU_DESCRIPTOR_HANDLE);
using CreateListFn = HRESULT (STDMETHODCALLTYPE*)(ID3D12Device*, UINT, D3D12_COMMAND_LIST_TYPE,
    ID3D12CommandAllocator*, ID3D12PipelineState*, REFIID, void**);
using CreateList1Fn = HRESULT (STDMETHODCALLTYPE*)(ID3D12Device4*, UINT, D3D12_COMMAND_LIST_TYPE,
    D3D12_COMMAND_LIST_FLAGS, REFIID, void**);
using BindTargetsFn = void (STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT,
    const D3D12_CPU_DESCRIPTOR_HANDLE*, BOOL, const D3D12_CPU_DESCRIPTOR_HANDLE*);
using CloseFn = HRESULT (STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*);
using ResetFn = HRESULT (STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*,
    ID3D12CommandAllocator*, ID3D12PipelineState*);
using BarrierFn = void (STDMETHODCALLTYPE*)(ID3D12GraphicsCommandList*, UINT, const D3D12_RESOURCE_BARRIER*);

MethodHook<20, CreateRtvFn> createRtv;
MethodHook<12, CreateListFn> createList;
MethodHook<51, CreateList1Fn> createList1;
MethodHook<46, BindTargetsFn> bindTargets;
MethodHook<9, CloseFn> closeList;
MethodHook<10, ResetFn> resetList;
MethodHook<26, BarrierFn> resourceBarrier;

struct Graphics {
    ComPtr<ID3D12Device> device;
    ComPtr<ID3D12Resource> capture;
    ComPtr<ID3D12DescriptorHeap> srv;
    ComPtr<ID3D12RootSignature> root;
    struct Pipeline {
        DXGI_FORMAT format = DXGI_FORMAT_UNKNOWN;
        ComPtr<ID3D12PipelineState> state;
    };
    std::vector<Pipeline> pipelines;
    std::unordered_map<SIZE_T, ComPtr<ID3D12Resource>> phoneViews;
    struct Recording {
        ComPtr<ID3D12Resource> bound;
        std::uint64_t copiedAt = 0;
    };
    std::unordered_map<ID3D12GraphicsCommandList*, Recording> recordings;
    std::uint64_t capturedAt = 0;
    UINT rtvStride = 0;
    bool hooksReady = false;
};

std::mutex graphicsMutex;
std::unique_ptr<Graphics> graphics;
thread_local bool injectingCopy = false;
// A game list may still reference the capture when the profile is disabled or
// its device is replaced. Removed devices can be released immediately.
std::vector<std::unique_ptr<Graphics>> retiredGraphics;

void RetireGraphics() {
    drawnAt.store(0);
    if (!graphics) return;
    graphics->recordings.clear();
    graphics->phoneViews.clear();
    if (graphics->capture && SUCCEEDED(graphics->device->GetDeviceRemovedReason()))
        retiredGraphics.push_back(std::move(graphics));
    graphics.reset();
    retiredGraphics.erase(std::remove_if(retiredGraphics.begin(), retiredGraphics.end(),
        [](const auto& entry) { return FAILED(entry->device->GetDeviceRemovedReason()); }), retiredGraphics.end());
}

D3D12_RESOURCE_BARRIER Transition(ID3D12Resource* resource, D3D12_RESOURCE_STATES from,
                                  D3D12_RESOURCE_STATES to) {
    D3D12_RESOURCE_BARRIER barrier{};
    barrier.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;
    barrier.Transition = {resource, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, from, to};
    return barrier;
}

void CopyPhone(Graphics& gfx, ID3D12GraphicsCommandList* list, Graphics::Recording& recording) {
    if (!gfx.capture || !recording.bound || !requested.load()) return;
    auto* source = recording.bound.Get();
    auto* dest = gfx.capture.Get();
    const D3D12_RESOURCE_BARRIER copy[]{
        Transition(source, D3D12_RESOURCE_STATE_RENDER_TARGET, D3D12_RESOURCE_STATE_COPY_SOURCE),
        Transition(dest, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE, D3D12_RESOURCE_STATE_COPY_DEST)
    };
    const D3D12_RESOURCE_BARRIER restore[]{
        Transition(dest, D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE),
        Transition(source, D3D12_RESOURCE_STATE_COPY_SOURCE, D3D12_RESOURCE_STATE_RENDER_TARGET)
    };
    // The debug layer may forward a barrier through another hooked vtable.
    // Injected barriers must bypass tracking at every layer of that call.
    injectingCopy = true;
    list->ResourceBarrier(2, copy);
    list->CopyResource(dest, source);
    list->ResourceBarrier(2, restore);
    injectingCopy = false;
    recording.copiedAt = GetTickCount64();
}

void STDMETHODCALLTYPE CreateRtv(ID3D12Device* device, ID3D12Resource* resource,
                                const D3D12_RENDER_TARGET_VIEW_DESC* desc, D3D12_CPU_DESCRIPTOR_HANDLE handle) {
    createRtv.Original(device)(device, resource, desc, handle);
    const auto info = resource ? resource->GetDesc() : D3D12_RESOURCE_DESC{};
    const bool matches = info.Dimension == D3D12_RESOURCE_DIMENSION_TEXTURE2D &&
        info.Width == kPhoneWidth && info.Height == kPhoneHeight && info.Format == kPhoneFormat &&
        info.SampleDesc.Count == 1 && info.DepthOrArraySize == 1 && info.MipLevels == 1;
    std::lock_guard lock(graphicsMutex);
    if (!graphics || graphics->device.Get() != device) return;
    if (matches) graphics->phoneViews[handle.ptr] = resource;
    else graphics->phoneViews.erase(handle.ptr);
}

void STDMETHODCALLTYPE BindTargets(ID3D12GraphicsCommandList* list, UINT count,
                                  const D3D12_CPU_DESCRIPTOR_HANDLE* handles, BOOL contiguous,
                                  const D3D12_CPU_DESCRIPTOR_HANDLE* depth) {
    if (requested.load()) {
        std::lock_guard lock(graphicsMutex);
        if (graphics && graphics->hooksReady && graphics->capture && list->GetType() == D3D12_COMMAND_LIST_TYPE_DIRECT) {
            ID3D12Resource* next = nullptr;
            if (handles) {
                for (UINT i = 0; i < count && !next; ++i) {
                    const auto handle = contiguous ? handles[0].ptr + SIZE_T(i) * graphics->rtvStride : handles[i].ptr;
                    const auto it = graphics->phoneViews.find(handle);
                    if (it != graphics->phoneViews.end()) next = it->second.Get();
                }
            }
            auto it = graphics->recordings.find(list);
            if (it != graphics->recordings.end() && it->second.bound.Get() != next) {
                CopyPhone(*graphics, list, it->second);
                it->second.bound = next;
            } else if (next && it == graphics->recordings.end()) {
                graphics->recordings[list].bound = next;
            }
        }
    }
    bindTargets.Original(list)(list, count, handles, contiguous, depth);
}

void STDMETHODCALLTYPE ResourceBarrier(ID3D12GraphicsCommandList* list, UINT count,
                                      const D3D12_RESOURCE_BARRIER* barriers) {
    if (!injectingCopy && requested.load()) {
        std::lock_guard lock(graphicsMutex);
        if (graphics) {
            const auto it = graphics->recordings.find(list);
            if (it != graphics->recordings.end() && it->second.bound) {
                for (UINT i = 0; i < count; ++i) {
                    const auto& barrier = barriers[i];
                    if (barrier.Type != D3D12_RESOURCE_BARRIER_TYPE_TRANSITION ||
                        barrier.Transition.pResource != it->second.bound.Get()) continue;
                    if (barrier.Transition.StateBefore == D3D12_RESOURCE_STATE_RENDER_TARGET &&
                        barrier.Flags != D3D12_RESOURCE_BARRIER_FLAG_END_ONLY)
                        CopyPhone(*graphics, list, it->second);
                    it->second.bound.Reset();
                    break;
                }
            }
        }
    }
    resourceBarrier.Original(list)(list, count, barriers);
}

HRESULT STDMETHODCALLTYPE CloseList(ID3D12GraphicsCommandList* list) {
    std::uint64_t copiedAt = 0;
    ID3D12Resource* destination = nullptr;
    if (requested.load()) {
        std::lock_guard lock(graphicsMutex);
        if (graphics) {
            const auto it = graphics->recordings.find(list);
            if (it != graphics->recordings.end()) {
                CopyPhone(*graphics, list, it->second);
                copiedAt = it->second.copiedAt;
                destination = graphics->capture.Get();
                graphics->recordings.erase(it);
            }
        }
    }
    const auto hr = closeList.Original(list)(list);
    if (SUCCEEDED(hr) && copiedAt) {
        std::lock_guard lock(graphicsMutex);
        if (requested.load() && graphics && graphics->capture.Get() == destination)
            graphics->capturedAt = std::max(graphics->capturedAt, copiedAt);
    }
    return hr;
}

HRESULT STDMETHODCALLTYPE ResetList(ID3D12GraphicsCommandList* list, ID3D12CommandAllocator* allocator,
                                    ID3D12PipelineState* pipeline) {
    const auto hr = resetList.Original(list)(list, allocator, pipeline);
    if (SUCCEEDED(hr) && requested.load()) {
        std::lock_guard lock(graphicsMutex);
        if (graphics) graphics->recordings.erase(list);
    }
    return hr;
}

bool HookList(ID3D12GraphicsCommandList* list) {
    return resourceBarrier.Install(list, &ResourceBarrier) && resetList.Install(list, &ResetList) &&
        closeList.Install(list, &CloseList) && bindTargets.Install(list, &BindTargets);
}

void HookCreatedList(D3D12_COMMAND_LIST_TYPE type, void** result) {
    if (type != D3D12_COMMAND_LIST_TYPE_DIRECT || !result || !*result) return;
    ComPtr<ID3D12GraphicsCommandList> list;
    if (FAILED(static_cast<IUnknown*>(*result)->QueryInterface(IID_PPV_ARGS(&list)))) return;
    std::lock_guard lock(graphicsMutex);
    if (graphics) HookList(list.Get());
}

HRESULT STDMETHODCALLTYPE CreateList(ID3D12Device* device, UINT mask, D3D12_COMMAND_LIST_TYPE type,
                                    ID3D12CommandAllocator* allocator, ID3D12PipelineState* pipeline,
                                    REFIID iid, void** result) {
    const auto hr = createList.Original(device)(device, mask, type, allocator, pipeline, iid, result);
    if (SUCCEEDED(hr)) HookCreatedList(type, result);
    return hr;
}

HRESULT STDMETHODCALLTYPE CreateList1(ID3D12Device4* device, UINT mask, D3D12_COMMAND_LIST_TYPE type,
                                     D3D12_COMMAND_LIST_FLAGS flags, REFIID iid, void** result) {
    const auto hr = createList1.Original(device)(device, mask, type, flags, iid, result);
    if (SUCCEEDED(hr)) HookCreatedList(type, result);
    return hr;
}

bool CreateCapture(Graphics& gfx) {
    if (gfx.capture) return true;
    D3D12_HEAP_PROPERTIES heap{};
    heap.Type = D3D12_HEAP_TYPE_DEFAULT;
    heap.CreationNodeMask = heap.VisibleNodeMask = 1;
    D3D12_RESOURCE_DESC texture{};
    texture.Dimension = D3D12_RESOURCE_DIMENSION_TEXTURE2D;
    texture.Width = kPhoneWidth;
    texture.Height = kPhoneHeight;
    texture.DepthOrArraySize = texture.MipLevels = 1;
    texture.Format = kPhoneFormat;
    texture.SampleDesc.Count = 1;
    D3D12_DESCRIPTOR_HEAP_DESC srvDesc{D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV, 1,
                                       D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE, 0};
    ComPtr<ID3D12DescriptorHeap> srv;
    if (FAILED(gfx.device->CreateDescriptorHeap(&srvDesc, IID_PPV_ARGS(&srv))) ||
        FAILED(gfx.device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &texture,
            D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE, nullptr, IID_PPV_ARGS(&gfx.capture)))) return false;

    // The sRGB SRV decodes phone colors to linear on sampling.
    D3D12_SHADER_RESOURCE_VIEW_DESC view{};
    view.Format = kPhoneFormat;
    view.ViewDimension = D3D12_SRV_DIMENSION_TEXTURE2D;
    view.Shader4ComponentMapping = D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING;
    view.Texture2D.MipLevels = 1;
    gfx.device->CreateShaderResourceView(gfx.capture.Get(), &view, srv->GetCPUDescriptorHandleForHeapStart());
    gfx.srv = std::move(srv);
    return true;
}

constexpr char kShader[] = R"hlsl(
cbuffer Layout : register(b0) {
    float2 extent;
    float2 bezelOrigin;
    float2 bezelSize;
    float colorScale;
    float encodeSrgb;
};
Texture2D phone : register(t0);
SamplerState clampSampler : register(s0);

float4 VS(uint vertex : SV_VertexID) : SV_Position {
    const float2 p = float2((vertex << 1) & 2, vertex & 2);
    return float4(p * float2(2, -2) + float2(-1, 1), 0, 1);
}

float roundedRect(float2 p, float2 size, float radius) {
    const float2 d = abs(p - size * 0.5) - size * 0.5 + radius;
    return length(max(d, 0)) + min(max(d.x, d.y), 0) - radius;
}

float3 toSrgb(float3 colorLinear) {
    return lerp(12.92 * colorLinear, 1.055 * pow(max(colorLinear, 0), 1.0 / 2.4) - 0.055,
                step(0.0031308, colorLinear));
}

float4 PS(float4 pos : SV_Position) : SV_Target {
    const float2 p = clamp(pos.xy, 0, extent) - bezelOrigin;
    const float bezel = saturate(0.5 - roundedRect(p, bezelSize, 14));
    const float shadow = 0.32 * (1 - smoothstep(0, 13, roundedRect(p - float2(0, 4), bezelSize, 14)));
    const float2 screenPos = p - 6;
    const float2 screenSize = bezelSize - 12;
    const float screen = saturate(0.5 - roundedRect(screenPos, screenSize, 8));
    const float2 uv = screenPos / screenSize;
    const float2 duvX = ddx(uv);
    const float2 duvY = ddy(uv);
    const float3 phoneColor = 0.25 * (
        phone.Sample(clampSampler, saturate(uv + 0.375 * duvX + 0.125 * duvY)).rgb +
        phone.Sample(clampSampler, saturate(uv - 0.125 * duvX + 0.375 * duvY)).rgb +
        phone.Sample(clampSampler, saturate(uv - 0.375 * duvX - 0.125 * duvY)).rgb +
        phone.Sample(clampSampler, saturate(uv + 0.125 * duvX - 0.375 * duvY)).rgb);
    const float3 colorLinear = lerp(float3(0.012, 0.014, 0.018), phoneColor, screen) * colorScale;
    const float3 rgb = encodeSrgb ? toSrgb(colorLinear) : colorLinear;
    return float4(rgb * bezel, bezel + shadow * (1 - bezel));
}
)hlsl";

bool CreateRoot(Graphics& gfx) {
    if (gfx.root) return true;
    D3D12_DESCRIPTOR_RANGE texture{D3D12_DESCRIPTOR_RANGE_TYPE_SRV, 1, 0, 0, 0};
    D3D12_ROOT_PARAMETER params[2]{};
    params[0].ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;
    params[0].DescriptorTable = {1, &texture};
    params[0].ShaderVisibility = D3D12_SHADER_VISIBILITY_PIXEL;
    params[1].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
    params[1].Constants = {0, 0, 8};
    params[1].ShaderVisibility = D3D12_SHADER_VISIBILITY_PIXEL;
    D3D12_STATIC_SAMPLER_DESC sampler{};
    sampler.Filter = D3D12_FILTER_MIN_MAG_MIP_LINEAR;
    sampler.AddressU = sampler.AddressV = sampler.AddressW = D3D12_TEXTURE_ADDRESS_MODE_CLAMP;
    sampler.MaxAnisotropy = 1;
    sampler.ComparisonFunc = D3D12_COMPARISON_FUNC_ALWAYS;
    sampler.MaxLOD = D3D12_FLOAT32_MAX;
    sampler.ShaderVisibility = D3D12_SHADER_VISIBILITY_PIXEL;
    D3D12_ROOT_SIGNATURE_DESC desc{2, params, 1, &sampler, D3D12_ROOT_SIGNATURE_FLAG_NONE};
    ComPtr<ID3DBlob> blob;
    return SUCCEEDED(D3D12SerializeRootSignature(&desc, D3D_ROOT_SIGNATURE_VERSION_1, &blob, nullptr)) &&
        SUCCEEDED(gfx.device->CreateRootSignature(0, blob->GetBufferPointer(), blob->GetBufferSize(),
                                                IID_PPV_ARGS(&gfx.root)));
}

ID3D12PipelineState* PipelineFor(Graphics& gfx, DXGI_FORMAT format) {
    for (const auto& pipeline : gfx.pipelines)
        if (pipeline.format == format) return pipeline.state.Get();
    auto& entry = gfx.pipelines.emplace_back();
    entry.format = format;
    if (!CreateRoot(gfx)) return nullptr;

    ComPtr<ID3DBlob> vs, ps;
    if (FAILED(D3DCompile(kShader, sizeof(kShader) - 1, "coop phone", nullptr, nullptr, "VS", "vs_5_0",
                         D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &vs, nullptr)) ||
        FAILED(D3DCompile(kShader, sizeof(kShader) - 1, "coop phone", nullptr, nullptr, "PS", "ps_5_0",
                         D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &ps, nullptr))) {
        SHVI_LOG("coop phone: could not compile phone overlay shaders");
        return nullptr;
    }
    D3D12_GRAPHICS_PIPELINE_STATE_DESC desc{};
    desc.pRootSignature = gfx.root.Get();
    desc.VS = {vs->GetBufferPointer(), vs->GetBufferSize()};
    desc.PS = {ps->GetBufferPointer(), ps->GetBufferSize()};
    auto& blend = desc.BlendState.RenderTarget[0];
    blend.BlendEnable = TRUE;
    blend.SrcBlend = blend.SrcBlendAlpha = D3D12_BLEND_ONE;
    blend.DestBlend = blend.DestBlendAlpha = D3D12_BLEND_INV_SRC_ALPHA;
    blend.BlendOp = blend.BlendOpAlpha = D3D12_BLEND_OP_ADD;
    blend.LogicOp = D3D12_LOGIC_OP_NOOP;
    blend.RenderTargetWriteMask = D3D12_COLOR_WRITE_ENABLE_ALL;
    desc.SampleMask = UINT_MAX;
    desc.RasterizerState.FillMode = D3D12_FILL_MODE_SOLID;
    desc.RasterizerState.CullMode = D3D12_CULL_MODE_NONE;
    desc.RasterizerState.DepthClipEnable = TRUE;
    desc.DepthStencilState.DepthWriteMask = D3D12_DEPTH_WRITE_MASK_ZERO;
    desc.DepthStencilState.DepthFunc = D3D12_COMPARISON_FUNC_ALWAYS;
    const D3D12_DEPTH_STENCILOP_DESC stencil{D3D12_STENCIL_OP_KEEP, D3D12_STENCIL_OP_KEEP,
        D3D12_STENCIL_OP_KEEP, D3D12_COMPARISON_FUNC_ALWAYS};
    desc.DepthStencilState.FrontFace = desc.DepthStencilState.BackFace = stencil;
    desc.PrimitiveTopologyType = D3D12_PRIMITIVE_TOPOLOGY_TYPE_TRIANGLE;
    desc.NumRenderTargets = 1;
    desc.RTVFormats[0] = format;
    desc.SampleDesc.Count = 1;
    if (FAILED(gfx.device->CreateGraphicsPipelineState(&desc, IID_PPV_ARGS(&entry.state))))
        SHVI_LOG("coop phone: could not create PSO (format %d)", static_cast<int>(format));
    return entry.state.Get();
}

void Present(const overlay::PresentContext& ctx, void*) {
    {
        std::lock_guard lock(graphicsMutex);
        if (!imageBase.load()) return;
        if (graphics && (graphics->device.Get() != ctx.device || FAILED(ctx.device->GetDeviceRemovedReason())))
            RetireGraphics();
        if (FAILED(ctx.device->GetDeviceRemovedReason())) return;
        if (!graphics) {
            graphics = std::make_unique<Graphics>();
            graphics->device = ctx.device;
            graphics->rtvStride = ctx.device->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_RTV);
            graphics->hooksReady = createRtv.Install(ctx.device, &CreateRtv) && HookList(ctx.list);
            createList.Install(ctx.device, &CreateList);
            ComPtr<ID3D12Device4> device4;
            if (SUCCEEDED(ctx.device->QueryInterface(IID_PPV_ARGS(&device4)))) createList1.Install(device4.Get(), &CreateList1);
            if (!graphics->hooksReady) SHVI_LOG("coop phone: could not install capture hooks");
            else if (!CreateCapture(*graphics)) SHVI_LOG("coop phone: could not initialize capture texture");
        }
        if (requested.load()) {
            auto& gfx = *graphics;
            const auto format = static_cast<DXGI_FORMAT>(ctx.format);
            const bool scRgb = format == DXGI_FORMAT_R16G16B16A16_FLOAT;
            const bool srgbRtv = format == DXGI_FORMAT_R8G8B8A8_UNORM_SRGB || format == DXGI_FORMAT_B8G8R8A8_UNORM_SRGB;
            if (!scRgb && !srgbRtv && format != DXGI_FORMAT_R8G8B8A8_UNORM && format != DXGI_FORMAT_B8G8R8A8_UNORM)
                return;
            const auto now = GetTickCount64();
            if (!gfx.hooksReady || !CreateCapture(gfx) || !IsFresh(gfx.capturedAt, now)) return;
            auto* pipeline = PipelineFor(gfx, format);
            if (!pipeline || ctx.width < 64 || ctx.height < 64) return;

            constexpr float margin = 24.0f;
            const float height = std::min(float(ctx.height) * 0.48f, (float(ctx.width) - margin - 12.0f) * 2.0f);
            const float bezelWidth = height * 0.5f + 12.0f, bezelHeight = height + 12.0f;
            const float x = float(ctx.width) - bezelWidth - margin;
            const float y = float(ctx.height) - bezelHeight - margin;
            const float constants[]{float(ctx.width), float(ctx.height), x, y, bezelWidth, bezelHeight,
                                    scRgb ? 2.5f : 1.0f, !scRgb && !srgbRtv ? 1.0f : 0.0f};
            const D3D12_RECT scissor{LONG(std::max(0.0f, x - 14.0f)), LONG(std::max(0.0f, y - 14.0f)),
                                    LONG(ctx.width), LONG(ctx.height)};
            ID3D12DescriptorHeap* heaps[]{gfx.srv.Get()};
            ctx.list->RSSetScissorRects(1, &scissor);
            ctx.list->SetDescriptorHeaps(1, heaps);
            ctx.list->SetGraphicsRootSignature(gfx.root.Get());
            ctx.list->SetPipelineState(pipeline);
            ctx.list->SetGraphicsRootDescriptorTable(0, gfx.srv->GetGPUDescriptorHandleForHeapStart());
            ctx.list->SetGraphicsRoot32BitConstants(1, 8, constants, 0);
            ctx.list->IASetPrimitiveTopology(D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
            ctx.list->DrawInstanced(3, 1, 0, 0);
            const D3D12_RECT full{0, 0, LONG(ctx.width), LONG(ctx.height)};
            ctx.list->RSSetScissorRects(1, &full);
            drawnAt.store(gfx.capturedAt);
            return;
        }
    }
    // Bootstrap on the first Present. Leave the SDK's idle overlay path
    // available once the hooks are installed and the phone is closed.
    overlay::UnregisterPresent(&Present, nullptr);
    if (requested.load()) overlay::RegisterPresent(&Present, nullptr);
}

void SetMode(std::int32_t active) {
    const bool wanted = active && imageBase.load();
    if (requested.exchange(wanted) == wanted) return;
    if (wanted) {
        overlay::RegisterPresent(&Present, nullptr);
    } else {
        overlay::UnregisterPresent(&Present, nullptr);
        drawnAt.store(0);
        std::lock_guard lock(graphicsMutex);
        if (graphics) {
            graphics->recordings.clear();
            graphics->capturedAt = 0;
        }
    }
}

void Bind(EngineTable& table, std::uintptr_t base, std::size_t size) {
    if (!VerifyAppManager(base, size)) {
        SHVI_LOG("coop phone: app manager signature unavailable");
        return;
    }
    imageBase.store(base);
    table.Bind<std::int32_t()>(EngineHash("VI_COOP_PHONE_STATE"), &State);
    table.Bind<void(std::int32_t)>(EngineHash("VI_COOP_PHONE_OVERLAY_MODE"), &SetMode);
    overlay::RegisterPresent(&Present, nullptr);
}

void Disable() {
    imageBase.store(0);
    requested.store(false);
    overlay::UnregisterPresent(&Present, nullptr);
    std::lock_guard lock(graphicsMutex);
    createRtv.Disable();
    createList.Disable();
    createList1.Disable();
    bindTargets.Disable();
    closeList.Disable();
    resetList.Disable();
    resourceBarrier.Disable();
    MH_ApplyQueued();
    RetireGraphics();
}

} // namespace coop_phone_bridge
