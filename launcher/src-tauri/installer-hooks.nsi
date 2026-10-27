; Hooks NSIS de Tauri 2 para ValdrenLauncher.
; Antes de instalar (también en la autoactualización) se cierra el launcher que esté abierto; el cliente del juego
; (Valdren.exe, en %LOCALAPPDATA%\Valdren\cliente) no se toca: el instalador no lo trae ni lo borra.
!macro NSIS_HOOK_PREINSTALL
  nsExec::ExecToLog 'taskkill /F /IM ValdrenLauncher.exe /T'
  Sleep 300
!macroend
