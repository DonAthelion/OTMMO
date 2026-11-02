/*
 * VALDREN: la parte de WebView2 del reproductor del tocadiscos (Windows). Ver webview2host.h y win32webview.h.
 *
 * Fuera de la cabecera precompilada y del unity build (CMake) y SIN cabeceras del framework (choque con `Windows`).
 */

#ifdef OTCLIENT_WEBVIEW2

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <shellapi.h>
#include <objbase.h>
#include <wrl.h>

#include <WebView2.h>
#include <WebView2EnvironmentOptions.h>

#include <algorithm>
#include <cstdio>
#include <cwchar>
#include <filesystem>
#include <fstream>
#include <string>
#include <utility>

#include "webview2host.h"

using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;

namespace
{
    // La pagina anfitriona se sirve desde disco con este nombre: es uno de los origenes que el reproductor publicado
    // (web/tocadiscos/reproductor.html, lista PADRES) ya acepta como padre, el mismo que usa ValdrenLauncher.
    constexpr wchar_t HOST[] = L"tauri.localhost";
    constexpr wchar_t PAGINA[] = L"https://tauri.localhost/anfitrion.html";
    constexpr wchar_t PREFIJO[] = L"https://tauri.localhost/";
    // Sonar sin clic: el reproductor arranca solo al acercarse al tocadiscos (en el juego no hay "gesto" en la pagina).
    constexpr wchar_t ARGUMENTOS[] = L"--autoplay-policy=no-user-gesture-required --disable-features=msSmartScreenProtection";

    bool empiezaPor(const wchar_t* s, const wchar_t* prefijo)
    {
        return s && wcsncmp(s, prefijo, wcslen(prefijo)) == 0;
    }

    std::wstring aUtf16(const std::string& s)
    {
        if (s.empty())
            return {};
        const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
        std::wstring w(static_cast<size_t>(std::max(0, n)), L'\0');
        if (n > 0)
            MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), w.data(), n);
        return w;
    }

    std::string aUtf8(const wchar_t* w)
    {
        if (!w || !*w)
            return {};
        const int len = static_cast<int>(wcslen(w));
        const int n = WideCharToMultiByte(CP_UTF8, 0, w, len, nullptr, 0, nullptr, nullptr);
        std::string s(static_cast<size_t>(std::max(0, n)), '\0');
        if (n > 0)
            WideCharToMultiByte(CP_UTF8, 0, w, len, s.data(), n, nullptr, nullptr);
        return s;
    }

    std::string hex(HRESULT hr)
    {
        char b[16];
        std::snprintf(b, sizeof(b), "0x%08X", static_cast<unsigned>(hr));
        return b;
    }

    std::filesystem::path carpetaDatos()
    {
        // %LOCALAPPDATA%\Valdren\WebView2 (cache y cookies de la vista; ni en Roaming ni junto al .exe)
        const wchar_t* local = _wgetenv(L"LOCALAPPDATA");
        std::error_code ec;
        std::filesystem::path base = local && *local ? std::filesystem::path(local) : std::filesystem::temp_directory_path(ec);
        return base / L"Valdren" / L"WebView2";
    }
}

struct WebView2Host::Impl
{
    Avisos avisos;
    ComPtr<ICoreWebView2Environment> env;
    ComPtr<ICoreWebView2Controller> controller;
    ComPtr<ICoreWebView2> view;
    HWND parent{ nullptr };
    RECT bounds{ 0, 0, 0, 0 };
    bool visible{ false };
    bool creating{ false };
    unsigned gen{ 0 }; // sube al cerrar: lo que llegue de una creacion anterior se tira

    void fallo(const char* donde, HRESULT hr)
    {
        if (avisos.registro)
            avisos.registro(std::string("WebView2: ") + donde + " fallo (" + hex(hr) + ")");
        if (avisos.mensaje)
            avisos.mensaje(std::string(R"({"tipo":"fallo","donde":")") + donde + R"(","hr":")" + hex(hr) + R"("})");
    }

    void reset()
    {
        if (controller)
            controller->Close();
        view.Reset();
        controller.Reset();
        env.Reset();
        creating = false;
        ++gen;
    }

    // la vista ya existe: ajustes, eventos y a cargar la pagina
    HRESULT preparar(ICoreWebView2Controller* c, const std::wstring& carpetaHost)
    {
        controller = c;
        controller->get_CoreWebView2(&view);
        if (!view)
            return E_POINTER;

        ComPtr<ICoreWebView2Settings> ajustes;
        if (SUCCEEDED(view->get_Settings(&ajustes)) && ajustes) {
            ajustes->put_AreDevToolsEnabled(FALSE);
            ajustes->put_AreDefaultContextMenusEnabled(FALSE);
            ajustes->put_IsStatusBarEnabled(FALSE);
            ajustes->put_IsZoomControlEnabled(FALSE);
            ajustes->put_IsBuiltInErrorPageEnabled(FALSE);
            ComPtr<ICoreWebView2Settings3> ajustes3;
            if (SUCCEEDED(ajustes.As(&ajustes3)))
                ajustes3->put_AreBrowserAcceleratorKeysEnabled(FALSE); // F5, Ctrl+F... son del juego
        }

        // fondo del marco VALDREN mientras carga (nada de destello blanco)
        ComPtr<ICoreWebView2Controller2> c2;
        if (SUCCEEDED(controller.As(&c2)))
            c2->put_DefaultBackgroundColor(COREWEBVIEW2_COLOR{ 255, 0x10, 0x16, 0x1C });

        ComPtr<ICoreWebView2Controller3> c3;
        if (SUCCEEDED(controller.As(&c3))) {
            double s = 1.0;
            if (SUCCEEDED(c3->get_RasterizationScale(&s)) && s > 0 && avisos.escala)
                avisos.escala(s);
            EventRegistrationToken t{};
            c3->add_RasterizationScaleChanged(Callback<ICoreWebView2RasterizationScaleChangedEventHandler>(
                [this](ICoreWebView2Controller* sender, IUnknown*) -> HRESULT {
                ComPtr<ICoreWebView2Controller3> x;
                double s = 1.0;
                if (sender && SUCCEEDED(sender->QueryInterface(IID_PPV_ARGS(&x))) && SUCCEEDED(x->get_RasterizationScale(&s)) && s > 0 && avisos.escala)
                    avisos.escala(s);
                return S_OK;
            }).Get(), &t);
        }

        ComPtr<ICoreWebView2_3> v3;
        if (FAILED(view.As(&v3)))
            return E_NOINTERFACE;
        const HRESULT hm = v3->SetVirtualHostNameToFolderMapping(HOST, carpetaHost.c_str(), COREWEBVIEW2_HOST_RESOURCE_ACCESS_KIND_DENY);
        if (FAILED(hm))
            return hm;

        EventRegistrationToken t{};
        // solo la pagina anfitriona habla con el juego (el iframe del reproductor no tiene chrome.webview)
        view->add_WebMessageReceived(Callback<ICoreWebView2WebMessageReceivedEventHandler>(
            [this](ICoreWebView2*, ICoreWebView2WebMessageReceivedEventArgs* args) -> HRESULT {
            LPWSTR fuente = nullptr;
            args->get_Source(&fuente);
            const bool nuestra = empiezaPor(fuente, PREFIJO);
            if (fuente)
                CoTaskMemFree(fuente);
            if (!nuestra)
                return S_OK;
            LPWSTR texto = nullptr;
            if (SUCCEEDED(args->TryGetWebMessageAsString(&texto)) && texto) {
                std::string s = aUtf8(texto);
                CoTaskMemFree(texto);
                if (s.size() <= 4096 && avisos.mensaje)
                    avisos.mensaje(std::move(s));
            }
            return S_OK;
        }).Get(), &t);

        // arriba solo la pagina anfitriona (el reproductor va en su iframe)
        view->add_NavigationStarting(Callback<ICoreWebView2NavigationStartingEventHandler>(
            [](ICoreWebView2*, ICoreWebView2NavigationStartingEventArgs* args) -> HRESULT {
            LPWSTR uri = nullptr;
            args->get_Uri(&uri);
            if (!empiezaPor(uri, PREFIJO))
                args->put_Cancel(TRUE);
            if (uri)
                CoTaskMemFree(uri);
            return S_OK;
        }).Get(), &t);

        // ventanas nuevas (el logo de YouTube, "ver en YouTube"): al navegador del sistema, nunca dentro del juego
        view->add_NewWindowRequested(Callback<ICoreWebView2NewWindowRequestedEventHandler>(
            [](ICoreWebView2*, ICoreWebView2NewWindowRequestedEventArgs* args) -> HRESULT {
            args->put_Handled(TRUE);
            LPWSTR uri = nullptr;
            args->get_Uri(&uri);
            if (empiezaPor(uri, L"https://www.youtube.com/") || empiezaPor(uri, L"https://youtube.com/") ||
                empiezaPor(uri, L"https://m.youtube.com/") || empiezaPor(uri, L"https://youtu.be/"))
                ShellExecuteW(nullptr, L"open", uri, nullptr, nullptr, SW_SHOWNORMAL);
            if (uri)
                CoTaskMemFree(uri);
            return S_OK;
        }).Get(), &t);

        // si se cae el proceso del navegador o el de la pagina, el juego lo sabe (la vuelve a abrir o pasa al launcher)
        view->add_ProcessFailed(Callback<ICoreWebView2ProcessFailedEventHandler>(
            [this](ICoreWebView2*, ICoreWebView2ProcessFailedEventArgs* args) -> HRESULT {
            COREWEBVIEW2_PROCESS_FAILED_KIND kind{};
            args->get_ProcessFailedKind(&kind);
            if (avisos.registro)
                avisos.registro("WebView2: proceso caido (" + std::to_string(static_cast<int>(kind)) + ")");
            if (kind == COREWEBVIEW2_PROCESS_FAILED_KIND_BROWSER_PROCESS_EXITED ||
                kind == COREWEBVIEW2_PROCESS_FAILED_KIND_RENDER_PROCESS_EXITED) {
                // no se cierra dentro de su propio evento: lo hace quien recibe el aviso, en otra vuelta
                if (avisos.caido)
                    avisos.caido();
            }
            return S_OK;
        }).Get(), &t);

        controller->put_Bounds(bounds);
        controller->put_IsVisible(visible ? TRUE : FALSE);
        view->Navigate(PAGINA);
        // crear la vista no debe quitarle el teclado al juego
        if (GetForegroundWindow() == parent)
            SetFocus(parent);
        return S_OK;
    }
};

bool WebView2Host::disponible(std::string& version, long& hr)
{
    LPWSTR ver = nullptr;
    const HRESULT r = GetAvailableCoreWebView2BrowserVersionString(nullptr, &ver);
    hr = static_cast<long>(r);
    const bool ok = SUCCEEDED(r) && ver && *ver;
    if (ver) {
        version = aUtf8(ver);
        CoTaskMemFree(ver);
    }
    return ok;
}

WebView2Host::WebView2Host(Avisos avisos) : m(new Impl())
{
    m->avisos = std::move(avisos);
}

WebView2Host::~WebView2Host()
{
    if (m) {
        m->reset();
        delete m;
    }
}

bool WebView2Host::abierta() const
{
    return m && (m->controller || m->creating);
}

bool WebView2Host::abrir(void* ventana, const std::string& html)
{
    if (m->controller || m->creating)
        return true;

    const HRESULT co = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (co == RPC_E_CHANGED_MODE) {
        m->fallo("CoInitializeEx", co);
        return false;
    }

    m->parent = static_cast<HWND>(ventana);
    if (!m->parent) {
        m->fallo("ventana", E_HANDLE);
        return false;
    }

    const auto datos = carpetaDatos();
    const auto anfitrion = datos / L"anfitrion";
    std::error_code ec;
    std::filesystem::create_directories(anfitrion, ec);
    {
        std::ofstream f(anfitrion / L"anfitrion.html", std::ios::binary | std::ios::trunc);
        f.write(html.data(), static_cast<std::streamsize>(html.size()));
        if (!f) {
            m->fallo("anfitrion.html", E_ACCESSDENIED);
            return false;
        }
    }

    // el juego pinta con D3D (ANGLE) en toda el area cliente: que no pise a la ventana hija
    const LONG_PTR estilo = GetWindowLongPtrW(m->parent, GWL_STYLE);
    if (!(estilo & WS_CLIPCHILDREN))
        SetWindowLongPtrW(m->parent, GWL_STYLE, estilo | WS_CLIPCHILDREN);

    auto opciones = Microsoft::WRL::Make<CoreWebView2EnvironmentOptions>();
    if (opciones)
        opciones->put_AdditionalBrowserArguments(ARGUMENTOS);

    m->creating = true;
    const unsigned gen = m->gen;
    Impl* im = m;
    const std::wstring carpetaHost = anfitrion.wstring();

    const HRESULT hr = CreateCoreWebView2EnvironmentWithOptions(nullptr, datos.wstring().c_str(), opciones.Get(),
        Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
            [im, gen, carpetaHost](HRESULT res, ICoreWebView2Environment* env) -> HRESULT {
        if (gen != im->gen)
            return S_OK;
        if (FAILED(res) || !env) {
            im->creating = false;
            im->fallo("entorno", FAILED(res) ? res : E_POINTER);
            return S_OK;
        }
        im->env = env;
        const HRESULT hc = env->CreateCoreWebView2Controller(im->parent,
            Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
                [im, gen, carpetaHost](HRESULT res2, ICoreWebView2Controller* controller) -> HRESULT {
            if (gen != im->gen) {
                if (controller)
                    controller->Close();
                return S_OK;
            }
            im->creating = false;
            if (FAILED(res2) || !controller) {
                im->reset();
                im->fallo("vista", FAILED(res2) ? res2 : E_POINTER);
                return S_OK;
            }
            const HRESULT hp = im->preparar(controller, carpetaHost);
            if (FAILED(hp)) {
                im->reset();
                im->fallo("preparar", hp);
            }
            return S_OK;
        }).Get());
        if (FAILED(hc)) {
            im->creating = false;
            im->fallo("CreateCoreWebView2Controller", hc);
        }
        return S_OK;
    }).Get());

    if (FAILED(hr)) {
        m->creating = false;
        m->fallo("CreateCoreWebView2EnvironmentWithOptions", hr);
        return false;
    }
    return true;
}

void WebView2Host::cerrar()
{
    m->reset();
}

void WebView2Host::enviar(const std::string& jsonUtf8)
{
    if (m->view)
        m->view->PostWebMessageAsJson(aUtf16(jsonUtf8).c_str());
}

void WebView2Host::colocar(int x, int y, int ancho, int alto)
{
    m->bounds = RECT{ x, y, x + std::max(0, ancho), y + std::max(0, alto) };
    if (m->controller)
        m->controller->put_Bounds(m->bounds);
}

void WebView2Host::mostrar(bool visible)
{
    m->visible = visible;
    if (m->controller)
        m->controller->put_IsVisible(visible ? TRUE : FALSE);
}

void WebView2Host::devolverTeclado(bool forzar)
{
    const HWND w = m->parent;
    if (!w || GetForegroundWindow() != w || GetFocus() == w)
        return;
    if (!forzar) {
        if (!m->visible || (GetAsyncKeyState(VK_LBUTTON) & 0x8000) || (GetAsyncKeyState(VK_RBUTTON) & 0x8000))
            return;
        POINT p;
        if (!GetCursorPos(&p) || !ScreenToClient(w, &p) || PtInRect(&m->bounds, p))
            return;
    }
    SetFocus(w);
}

#endif
