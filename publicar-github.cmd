@echo off
REM ============================================================
REM  TEVISTO - Publicar el proyecto en GitHub (repositorio PRIVADO)
REM  Doble clic, sigue los pasos en pantalla y listo.
REM ============================================================
set PATH=%PATH%;%USERPROFILE%\dev\gh
cd /d "%~dp0"

echo Se abrira el navegador para iniciar sesion en GitHub.
echo Copia el codigo de un solo uso que aparecera aqui y pegalo en la web.
echo.
echo Si no tienes cuenta de GitHub: registrate gratis en https://github.com/signup
echo y vuelve a ejecutar este archivo.
echo.
pause

gh auth login --hostname github.com --git-protocol https --web
if errorlevel 1 (
  echo.
  echo No se completo el inicio de sesion. Ejecuta este archivo de nuevo.
  pause
  exit /b 1
)

echo.
echo Creando repositorio PRIVADO "armario-inteligente" y subiendo el proyecto...
gh repo create armario-inteligente --private --source . --remote origin --push
if errorlevel 1 (
  echo El repositorio puede que ya exista: intentando subir el codigo...
  git push -u origin master
)

echo.
echo ============================================================
echo  Hecho. Tu repositorio (accesible solo con tu cuenta o
echo  mediante invitacion/enlace):
gh repo view --json url --jq ".url"
echo ============================================================
echo.
pause
