// CI-only source of real DXGI presents. No game, assets or physical GPU.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d11.h>
#include <wrl/client.h>
#include <cstdio>

using Microsoft::WRL::ComPtr;
int main() {
    HWND win = CreateWindowExW(0, L"STATIC", L"Patrick recorder test",
        WS_OVERLAPPEDWINDOW | WS_VISIBLE, 0, 0, 192, 128, nullptr, nullptr,
        GetModuleHandleW(nullptr), nullptr);
    if (!win) return 1;
    DXGI_SWAP_CHAIN_DESC desc{};
    desc.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    desc.SampleDesc.Count = 1;
    desc.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    desc.BufferCount = 2;
    desc.OutputWindow = win;
    desc.Windowed = TRUE;
    desc.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    ComPtr<ID3D11Device> device;
    ComPtr<ID3D11DeviceContext> context;
    ComPtr<IDXGISwapChain> swap;
    HRESULT hr = D3D11CreateDeviceAndSwapChain(nullptr, D3D_DRIVER_TYPE_WARP,
        nullptr, 0, nullptr, 0, D3D11_SDK_VERSION, &desc, &swap, &device, nullptr, &context);
    if (FAILED(hr)) { std::fprintf(stderr, "WARP creation failed %08lX\n", hr); return 2; }
    ComPtr<ID3D11Texture2D> buffer;
    ComPtr<ID3D11RenderTargetView> target;
    if (FAILED(swap->GetBuffer(0, IID_PPV_ARGS(&buffer))) ||
        FAILED(device->CreateRenderTargetView(buffer.Get(), nullptr, &target))) return 3;
    MSG msg{};
    unsigned visible = 0, occluded = 0;
    std::printf("Virtual desktop %dx%d, %d monitors\n", GetSystemMetrics(SM_CXVIRTUALSCREEN),
        GetSystemMetrics(SM_CYVIRTUALSCREEN), GetSystemMetrics(SM_CMONITORS));
    for (int frame = 0; frame < 240; ++frame) {
        while (PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) DispatchMessageW(&msg);
        float color[] = {0.1f, 0.25f, frame/480.f, 1.f};
        context->ClearRenderTargetView(target.Get(), color);
        hr = swap->Present(0, 0);
        if (FAILED(hr)) { std::fprintf(stderr, "Present failed %08lX\n", hr); return 4; }
        visible += (hr == S_OK);
        occluded += (hr == DXGI_STATUS_OCCLUDED);
        Sleep(32);
    }
    std::printf("WARP completed. S_OK=%u, occluded=%u\n", visible, occluded);
    DestroyWindow(win);
    return 0;
}
