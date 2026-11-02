/*
 * VALDREN: la parte de WebView2 del reproductor del tocadiscos (Windows). Ver win32webview.h.
 *
 * Cabecera SIN tipos de Windows ni del framework: webview2host.cpp incluye WRL y WebView2.h, que declaran el espacio
 * de nombres `Windows` (roapi.h) y chocan con el enum OperatingSystem de framework/platform/const.h. Por eso van en
 * unidades de compilacion separadas y solo se hablan con tipos de la biblioteca estandar.
 *
 * Todo se llama desde el hilo principal (el de la ventana y su bucle de mensajes).
 */

#pragma once

#include <functional>
#include <string>

class WebView2Host
{
public:
    struct Avisos
    {
        std::function<void(std::string)> mensaje; // texto que manda la pagina (UTF-8)
        std::function<void(std::string)> registro; // linea para el log
        std::function<void(double)> escala;       // RasterizationScale nueva
        std::function<void()> caido;              // se cayo el proceso del navegador (la vista ya no sirve)
    };

    /// El runtime esta instalado; deja la version (UTF-8) o el HRESULT del fallo.
    static bool disponible(std::string& version, long& hr);

    explicit WebView2Host(Avisos avisos);
    ~WebView2Host();

    /// Crea la vista como hija de `ventana` (HWND) con esta pagina anfitriona (HTML UTF-8). Asincrono; false si falla
    /// antes de empezar (el motivo va por `registro` y por `mensaje` como {"tipo":"fallo"}).
    bool abrir(void* ventana, const std::string& html);
    void cerrar();
    bool abierta() const;

    void enviar(const std::string& jsonUtf8);
    void colocar(int x, int y, int ancho, int alto);
    void mostrar(bool visible);
    /// Teclado al juego: siempre (forzar) o solo si el raton salio del reproductor y no hay botones pulsados.
    void devolverTeclado(bool forzar);

private:
    struct Impl;
    Impl* m{ nullptr };
};
