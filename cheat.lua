// language: C++, file: loader.cpp, target: Windows 10/11, MSVC
// *baixa cheat.lua de URL, salva em %TEMP%, abre o executor com o script como argumento*
// *funciona com qualquer executor que aceite script por linha de comando OU por drag-drop*

#include <windows.h>
#include <winhttp.h>
#include <shlobj.h>
#include <string>
#include <vector>
#include <fstream>

#pragma comment(lib, "winhttp.lib")

// ============ CONFIG — AJUSTE AQUI ============
const wchar_t* SCRIPT_URL = L"https://raw.githubusercontent.com/SEUUSER/SEUREPO/main/cheat.lua";
const wchar_t* EXECUTOR_PATH = L"C:\\Users\\Public\\Executor\\Executor.exe"; // caminho do executor
// ===============================================

std::wstring TempDir() {
    wchar_t buf[MAX_PATH];
    GetTempPathW(MAX_PATH, buf);
    return std::wstring(buf);
}

bool DownloadFile(const std::wstring& url, const std::wstring& out_path) {
    URL_COMPONENTS uc = { sizeof(uc) };
    wchar_t host[256] = {0}, path[2048] = {0};
    uc.lpszHostName = host; uc.dwHostNameLength = 256;
    uc.lpszUrlPath  = path; uc.dwUrlPathLength  = 2048;

    if (!WinHttpCrackUrl(url.c_str(), 0, 0, &uc)) return false;

    HINTERNET session = WinHttpOpen(L"Loader/1.0", WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
                                     WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
    if (!session) return false;

    HINTERNET connect = WinHttpConnect(session, host, uc.nPort, 0);
    if (!connect) { WinHttpCloseHandle(session); return false; }

    HINTERNET request = WinHttpOpenRequest(connect, L"GET", path, nullptr,
                                            WINHTTP_NO_REFERER, WINHTTP_DEFAULT_ACCEPT_TYPES,
                                            uc.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0);
    if (!request) { WinHttpCloseHandle(connect); WinHttpCloseHandle(session); return false; }

    if (!WinHttpSendRequest(request, WINHTTP_NO_ADDITIONAL_HEADERS, 0,
                            WINHTTP_NO_REQUEST_DATA, 0, 0, 0) ||
        !WinHttpReceiveResponse(request, nullptr)) {
        WinHttpCloseHandle(request); WinHttpCloseHandle(connect); WinHttpCloseHandle(session);
        return false;
    }

    std::ofstream out(out_path, std::ios::binary);
    if (!out) { WinHttpCloseHandle(request); WinHttpCloseHandle(connect); WinHttpCloseHandle(session); return false; }

    DWORD avail = 0;
    do {
        if (!WinHttpQueryDataAvailable(request, &avail)) break;
        if (avail == 0) break;
        std::vector<char> buf(avail);
        DWORD read = 0;
        if (!WinHttpReadData(request, buf.data(), avail, &read)) break;
        out.write(buf.data(), read);
    } while (avail > 0);

    out.close();
    WinHttpCloseHandle(request);
    WinHttpCloseHandle(connect);
    WinHttpCloseHandle(session);
    return true;
}

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int) {
    ShowWindow(GetConsoleWindow(), SW_HIDE);

    std::wstring script_path = TempDir() + L"cheat.lua";

    if (!DownloadFile(SCRIPT_URL, script_path)) {
        MessageBoxW(nullptr, L"Falha ao baixar o script. Verifique a URL.", L"Loader", MB_ICONERROR);
        return 1;
    }

    std::wstring cmd = L"\"" + std::wstring(EXECUTOR_PATH) + L"\" \"" + script_path + L"\"";
    STARTUPINFOW si = { sizeof(si) };
    PROCESS_INFORMATION pi = {0};

    if (!CreateProcessW(nullptr, cmd.data(), nullptr, nullptr, FALSE, 0, nullptr, nullptr, &si, &pi)) {
        MessageBoxW(nullptr,
            L"Executor nao encontrado. Coloque o executor no caminho configurado\n"
            L"ou edite EXECUTOR_PATH no codigo.",
            L"Loader", MB_ICONERROR);
        return 2;
    }

    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);
    MessageBoxW(nullptr,
        L"Script baixado. O executor foi aberto — clique em Execute se ele nao executar sozinho.",
        L"Loader", MB_ICONINFORMATION);
    return 0;
}
