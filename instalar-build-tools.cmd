@echo off
REM ============================================================
REM  TEVISTO - Instalador de Visual Studio Build Tools 2022 (C++)
REM  Necesario para compilar la aplicacion para Windows (FASE 10)
REM  Uso: doble clic sobre este archivo y aceptar el aviso UAC.
REM ============================================================
net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Solicitando permisos de administrador... acepta el aviso de UAC.
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
echo.
echo Instalando Visual Studio Build Tools 2022 con carga de trabajo C++...
echo Puede tardar entre 10 y 30 minutos segun conexion. NO cierres esta ventana.
echo.
winget install --id Microsoft.VisualStudio.2022.BuildTools -e --silent --accept-package-agreements --accept-source-agreements --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
if %errorlevel% equ 0 (
  echo.
  echo INSTALACION COMPLETADA. Ejecuta "flutter doctor" para verificar.
) else (
  echo.
  echo ERROR durante la instalacion. Codigo: %errorlevel%
)
echo.
pause
