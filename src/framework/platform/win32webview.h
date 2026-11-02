/*
 * VALDREN: reproductor del tocadiscos dentro de la ventana del juego (Windows).
 *
 * Una vista de Microsoft Edge WebView2 como ventana HIJA de la ventana del juego (la de win32window). Carga una
 * pagina anfitriona (modules/game_tocadiscos/exe/anfitrion.html, servida desde disco como https://tauri.localhost/)
 * que mete en un iframe el reproductor publicado de YouTube (play.valdren-online.com/tocadiscos/reproductor.html),
 * igual que el juego web y que ValdrenLauncher. El modulo Lua game_tocadiscos lo maneja todo: que suena, donde va,
 * cuando se ve. Aqui solo se crea, se coloca y se pasan mensajes (texto JSON) en los dos sentidos.
 *
 * Hilos: Lua corre en el hilo de eventos y la ventana en el principal. Todo lo que toca WebView2 va al principal
 * (g_mainDispatcher); lo que llega de la pagina vuelve a Lua por g_dispatcher -> g_webview.onMessage(texto).
 *
 * Si WebView2 no esta instalado (o falla), isAvailable() es false o llega {"tipo":"fallo"} y el juego sigue igual.
 *
 * Esta unidad no ve WebView2.h: lo de WebView2 esta en webview2host.cpp (WRL declara un espacio de nombres
 * `Windows` que choca con framework/platform/const.h).
 */

#pragma once

#ifdef OTCLIENT_WEBVIEW2

#include <atomic>
#include <memory>
#include <string>

class Win32WebView
{
public:
    Win32WebView();
    ~Win32WebView();

    /// El runtime de WebView2 esta instalado (Edge WebView2 Runtime; viene con Windows 10/11 al dia).
    bool isAvailable();
    /// Version del runtime ("" si no hay).
    std::string getVersion();

    /// Crea la vista (si no existe) con esta pagina anfitriona (HTML, UTF-8). Asincrono: al cargar, la propia pagina
    /// avisa por mensaje. Devuelve false si no se puede ni intentar.
    bool open(const std::string& html);
    /// Destruye la vista (y con ella el reproductor y su audio).
    void close();
    bool isOpen() const { return m_open; }

    /// Mensaje para la pagina (JSON). Cadenas en cp1252/latin1, como todo el cliente.
    void postMessage(const std::string& json);
    /// Rectangulo en pixeles del area cliente de la ventana del juego.
    void setBounds(int x, int y, int width, int height);
    void setVisible(bool visible);
    /// Pixeles por px CSS de la pagina (RasterizationScale: DPI del monitor si el proceso es DPI-aware; si no, 1).
    double getScale() const { return m_scale.load(); }
    /// Devuelve el teclado al juego (tras pulsar en el reproductor). Solo si el juego es la ventana activa.
    void focusGame();
    /// Igual, pero solo si el raton ya no esta encima del reproductor ni hay un boton pulsado (Lua lo llama cada
    /// 250 ms mientras se ve): tras pulsar en el video el teclado vuelve solo al juego.
    void returnFocus();

    /// Al cerrar el juego (hilo principal).
    void terminate();

private:
    class WebView2Host* host(); // hilo principal; se crea la primera vez y no se destruye nunca (ver el .cpp)
    class WebView2Host* m_host{ nullptr };
    std::atomic<bool> m_open{ false };
    std::atomic<double> m_scale{ 1.0 };
    int m_available{ -1 };
    std::string m_version;
};

extern Win32WebView g_webview;

#endif
