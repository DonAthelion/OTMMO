/*
 * VALDREN: reproductor del tocadiscos dentro de la ventana del juego (Windows). Ver win32webview.h.
 *
 * Aqui solo los hilos y el puente con Lua; lo de WebView2 esta en webview2host.cpp.
 */

#ifdef WIN32
#ifdef OTCLIENT_WEBVIEW2

#include "win32window.h"
#include "win32webview.h"
#include "webview2host.h"

#include <framework/core/eventdispatcher.h>
#include <framework/luaengine/luainterface.h>
#include <framework/stdext/string.h>

Win32WebView g_webview;

namespace
{
    void aLua(std::string texto)
    {
        g_dispatcher.addEvent([texto = std::move(texto)] {
            g_lua.callGlobalField("g_webview", "onMessage", texto);
        });
    }
}

Win32WebView::Win32WebView() = default;
// m_host no se borra: sus llamadas de WebView2 pueden llegar hasta el ultimo momento y el proceso termina igual
Win32WebView::~Win32WebView() = default;

WebView2Host* Win32WebView::host()
{
    if (!m_host) {
        WebView2Host::Avisos avisos;
        avisos.mensaje = [](std::string s) { aLua(std::move(s)); };
        avisos.registro = [](std::string s) { g_logger.warning("[tocadiscos] {}", s); };
        avisos.escala = [this](double s) {
            m_scale = s;
            aLua(R"({"tipo":"escala"})");
        };
        avisos.caido = [this] {
            m_open = false;
            g_mainDispatcher.addEvent([this] { host()->cerrar(); });
            aLua(R"({"tipo":"caido"})");
        };
        m_host = new WebView2Host(std::move(avisos));
    }
    return m_host;
}

bool Win32WebView::isAvailable()
{
    if (m_available < 0) {
        long hr = 0;
        m_available = WebView2Host::disponible(m_version, hr) ? 1 : 0;
        if (m_available)
            g_logger.info("[tocadiscos] WebView2 {}", m_version);
        else
            g_logger.info("[tocadiscos] WebView2 no esta instalado ({:#010x})", static_cast<unsigned long>(hr));
    }
    return m_available == 1;
}

std::string Win32WebView::getVersion()
{
    isAvailable();
    return m_version;
}

bool Win32WebView::open(const std::string& html)
{
    if (!isAvailable() || html.empty())
        return false;
    if (m_open)
        return true;
    m_open = true;
    g_mainDispatcher.addEvent([this, html] {
        const HWND ventana = static_cast<WIN32Window&>(g_window).getWindowHandle();
        if (!host()->abrir(ventana, html))
            m_open = false;
    });
    return true;
}

void Win32WebView::close()
{
    m_open = false;
    g_mainDispatcher.addEvent([this] { host()->cerrar(); });
}

void Win32WebView::postMessage(const std::string& json)
{
    if (!m_open)
        return;
    // las cadenas de Lua van en cp1252 (como todo el cliente): a UTF-8 para la pagina
    g_mainDispatcher.addEvent([this, s = stdext::latin1_to_utf8(json)] { host()->enviar(s); });
}

void Win32WebView::setBounds(int x, int y, int width, int height)
{
    g_mainDispatcher.addEvent([this, x, y, width, height] { host()->colocar(x, y, width, height); });
}

void Win32WebView::setVisible(bool visible)
{
    g_mainDispatcher.addEvent([this, visible] { host()->mostrar(visible); });
}

void Win32WebView::focusGame()
{
    g_mainDispatcher.addEvent([this] { host()->devolverTeclado(true); });
}

void Win32WebView::returnFocus()
{
    g_mainDispatcher.addEvent([this] { host()->devolverTeclado(false); });
}

void Win32WebView::terminate()
{
    m_open = false;
    if (m_host)
        m_host->cerrar();
}

#endif
#endif
