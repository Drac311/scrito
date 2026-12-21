@echo off
chcp 65001 >nul
setlocal
title IA para Scrito
rem =====================================================================
rem  Lanzador de la IA para Scrito.
rem  Descarga de GitHub la ultima version del servidor y la abre.
rem  El servidor, tras 20 minutos sin uso, mira si hay version nueva en
rem  GitHub; si la hay, se cierra y este lanzador la instala y lo vuelve
rem  a abrir solo, con el mismo modelo, la misma URL y la misma clave.
rem  Este es el unico archivo que necesitas tener (puede ir en el Escritorio).
rem =====================================================================
set "DIR=%APPDATA%\Scrito\servidor"
if not exist "%DIR%" mkdir "%DIR%" >nul 2>&1
set "SRV=%DIR%\Abrir IA para Scrito.bat"
set "NEW=%DIR%\nuevo.tmp"
set "RAW=https://raw.githubusercontent.com/Drac311/scrito/main/herramientas/Abrir%%20IA%%20para%%20Scrito.bat"
set "SCRITO_LAUNCHER=1"
set "SCRITO_AUTO="

:actualizar
echo.
echo  Buscando la ultima version del servidor en GitHub...
del "%NEW%" >nul 2>&1
curl -fsSL --max-time 60 -o "%NEW%" "%RAW%?t=%RANDOM%%RANDOM%"
if errorlevel 1 goto sinRed
call :valido "%NEW%" || goto sinRed
if exist "%SRV%" fc /b "%SRV%" "%NEW%" >nul 2>&1 && (
  echo  Ya tienes la ultima version.
  del "%NEW%" >nul 2>&1
  goto arrancar
)
move /y "%NEW%" "%SRV%" >nul
echo  Version nueva instalada.
goto arrancar

:sinRed
del "%NEW%" >nul 2>&1
if exist "%SRV%" (
  echo  No he podido mirar GitHub; uso la version que ya tenias.
  goto arrancar
)
echo  No he podido descargar el servidor. Comprueba la conexion a internet y vuelve a abrir este archivo.
pause
exit /b 1

:arrancar
call "%SRV%"
set "RC=%errorlevel%"
if "%RC%"=="0" exit /b 0
if "%RC%"=="3" (
  set "SCRITO_AUTO=1"
  echo.
  echo  Actualizando el servidor y volviendo a abrirlo con el mismo modelo...
  timeout /t 3 /nobreak >nul
  goto actualizar
)
rem Algo ha fallado. Si ya estaba funcionando solo, se reintenta; si no, hace falta que mires el error.
if defined SCRITO_AUTO (
  echo  Algo ha fallado al volver a abrirlo. Lo intento otra vez en 1 minuto...
  timeout /t 60 /nobreak >nul
  goto actualizar
)
exit /b %RC%

:valido
for %%s in ("%~1") do if %%~zs lss 20000 exit /b 1
findstr /c:"#JS-START#" "%~1" >nul 2>&1 || exit /b 1
exit /b 0
