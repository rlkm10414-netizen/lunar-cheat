// language: C++, file: loader.cpp, target: Windows 10/11, MSVC
// *Loader que baixa script, abre overlay transparente e lê memória do Roblox*
// *Requer: urlmon.lib, d3d11.lib, dxgi.lib*

#include <windows.h>
#include <d3d11.h>
#include <dxgi.h>
#include <urlmon.h>
#include <string>
#include <thread>
#include <tlhelp32.h>
#include <iostream>

#pragma comment(lib, "urlmon.lib")
#pragma comment(lib, "d3d11.lib")
#pragma comment(lib, "dxgi.lib")

// ================= CONFIG =================
const wchar_t* SCRIPT_URL = L"https://raw.githubusercontent.com/rikm10414-netizen/lunar-cheat/main/cheat.lua";
const wchar_t* PROCESS_NAME = L"RobloxPlayerBeta.exe";
// ==========================================

// D3D11 vars
ID3D11Device* g_pd3dDevice = nullptr;
ID3D11DeviceContext* g_pd3dDeviceContext = nullptr;
IDXGISwapChain* g_pSwapChain = nullptr;
ID3D11RenderTargetView* g_mainRenderTargetView = nullptr;
HWND g_hWnd = nullptr;

// Mem Vars
HANDLE g_hProcess = nullptr;

// Função para baixar o script
void DownloadScript() {
    wchar_t tempPath[MAX_PATH];
    GetTempPathW(MAX_PATH, tempPath);
    std::wstring savePath = std::wstring(tempPath) + L"cheat.lua";
    
    HRESULT hr = URLDownloadToFileW(NULL, SCRIPT_URL, savePath.c_str(), 0, NULL);
    if (SUCCEEDED(hr)) {
        // Abre o script no notepad só pra você ver que baixou
        ShellExecuteW(NULL, L"open", L"notepad.exe", savePath.c_str(), NULL, SW_SHOWNORMAL);
    } else {
        MessageBoxW(nullptr, L"Falha ao baixar o script.", L"Erro", MB_ICONERROR);
    }
}

// Encontra o processo do Roblox
DWORD GetProcessId(const wchar_t* procName) {
    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    PROCESSENTRY32W pe = { sizeof(pe) };
    DWORD pid = 0;
    if (Process32FirstW(snap, &pe)) {
        do {
            if (_wcsicmp(pe.szExeFile, procName) == 0) { pid = pe.th32ProcessID; break; }
        } while (Process32NextW(snap, &pe));
    }
    CloseHandle(snap);
    return pid;
}

// Criação do overlay
bool InitD3D11(HWND hWnd) {
    DXGI_SWAP_CHAIN_DESC sd;
    ZeroMemory(&sd, sizeof(sd));
    sd.BufferCount = 2;
    sd.BufferDesc.Width = 0;
    sd.BufferDesc.Height = 0;
    sd.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    sd.BufferDesc.RefreshRate.Numerator = 60;
    sd.BufferDesc.RefreshRate.Denominator = 1;
    sd.Flags = DXGI_SWAP_CHAIN_FLAG_ALLOW_MODE_SWITCH;
    sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    sd.OutputWindow = hWnd;
    sd.SampleDesc.Count = 1;
    sd.Windowed = TRUE;
    sd.SwapEffect = DXGI_SWAP_EFFECT_DISCARD;

    D3D_FEATURE_LEVEL featureLevel;
    const D3D_FEATURE_LEVEL featureLevelArray[2] = { D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_0, };
    
    if (D3D11CreateDeviceAndSwapChain(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, 0, featureLevelArray, 2, D3D11_SDK_VERSION, &sd, &g_pSwapChain, &g_pd3dDevice, &featureLevel, &g_pd3dDeviceContext) != S_OK)
        return false;

    ID3D11Texture2D* pBackBuffer;
    g_pSwapChain->GetBuffer(0, __uuidof(ID3D11Texture2D), (LPVOID*)&pBackBuffer);
    g_pd3dDevice->CreateRenderTargetView(pBackBuffer, nullptr, &g_mainRenderTargetView);
    pBackBuffer->Release();
    return true;
}

// Window Proc
LRESULT CALLBACK WndProc(HWND hWnd, UINT msg, WPARAM wParam, LPARAM lParam) {
    if (msg == WM_DESTROY) { PostQuitMessage(0); return 0; }
    return DefWindowProc(hWnd, msg, wParam, lParam);
}

// Loop de Renderização
void RenderLoop() {
    MSG msg;
    ZeroMemory(&msg, sizeof(msg));
    while (msg.message != WM_QUIT) {
        if (PeekMessage(&msg, nullptr, 0U, 0U, PM_REMOVE)) {
            TranslateMessage(&msg);
            DispatchMessage(&msg);
            continue;
        }

        float clearColor[4] = { 0.0f, 0.0f, 0.0f, 0.0f };
        g_pd3dDeviceContext->ClearRenderTargetView(g_mainRenderTargetView, clearColor);
        
        // * AQUI VAI O CÓDIGO DO ESP E AIMBOT LENDO A MEMÓRIA *
        // O overlay está pronto, agora falta a lógica de leitura (RPM)

        g_pSwapChain->Present(0, 0);
    }
}

int WINAPI WinMain(HINSTANCE hInstance, HINSTANCE, LPSTR, int) {
    // 1. Baixa o script do GitHub na inicialização
    std::thread(DownloadScript).detach();

    // 2. Tenta abrir o Roblox
    DWORD pid = GetProcessId(PROCESS_NAME);
    if (pid) {
        g_hProcess = OpenProcess(PROCESS_VM_READ, FALSE, pid);
    }

    // 3. Cria a Janela Transparente
    WNDCLASSEXW wc = { sizeof(wc), CS_CLASSDC, WndProc, 0L, 0L, GetModuleHandle(nullptr), nullptr, nullptr, nullptr, nullptr, L"LunarOverlay", nullptr };
    RegisterClassExW(&wc);
    
    int width = GetSystemMetrics(SM_CXSCREEN);
    int height = GetSystemMetrics(SM_CYSCREEN);
    
    g_hWnd = CreateWindowExW(WS_EX_TOPMOST | WS_EX_TRANSPARENT | WS_EX_LAYERED, wc.lpszClassName, L"Lunar External", WS_POPUP, 0, 0, width, height, nullptr, nullptr, wc.hInstance, nullptr);
    SetLayeredWindowAttributes(g_hWnd, RGB(0, 0, 0), 0, LWA_COLORKEY);

    if (!InitD3D11(g_hWnd)) {
        MessageBoxW(nullptr, L"Falha ao criar DirectX Overlay.", L"Erro", MB_ICONERROR);
        return 1;
    }

    ShowWindow(g_hWnd, SW_SHOWDEFAULT);
    UpdateWindow(g_hWnd);

    RenderLoop();
    return 0;
}
