@echo off
REM ============================================================
REM  TEVISTO - Preparación completa para compilar la app Windows
REM  1) Activa el Modo Desarrollador (requerido por los plugins)
REM  2) Instala Visual Studio Build Tools 2022 con C++
REM  Uso: doble clic y acepta el aviso de administrador.
REM ============================================================
net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Solicitando permisos de administrador... acepta el aviso.
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
echo.
echo [1/2] Activando el Modo Desarrollador de Windows...
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /t REG_DWORD /f /v AllowDevelopmentWithoutDevLicense /d 1 >nul
if %errorlevel% equ 0 (echo       OK) else (echo       AVISO: no se pudo activar, activalo en Configuracion ^> Sistema ^> Para desarrolladores)
echo.
echo [2/2] Instalando Visual Studio Build Tools 2022 con C++...
echo       (10-30 minutos segun conexion; NO cierres esta ventana)
echo.
winget install --id Microsoft.VisualStudio.2022.BuildTools -e --silent --accept-package-agreements --accept-source-agreements --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
if %errorlevel% equ 0 (
  echo.
  echo INSTALACION COMPLETADA.
) else (
  echo.
  echo ERROR durante la instalacion. Codigo: %errorlevel%
)
echo.
echo Verificacion: abre una terminal nueva y ejecuta "flutter doctor"
echo debe mostrar [V] Visual Studio. Luego avisa para compilar la app Windows.
echo.
pause
