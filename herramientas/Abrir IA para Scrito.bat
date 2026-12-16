@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title IA para Scrito
cd /d "%~dp0"
set "CFG=%~dp0scrito-ia.cfg"

echo.
echo  ==============================================
echo     IA local para Scrito  (Ollama o llama.cpp)
echo  ==============================================
echo.

rem --- Node.js hace falta para easytyga ---
where npx >nul 2>&1
if errorlevel 1 (
  echo  No encuentro Node.js, que hace falta para easytyga.
  echo  Instalalo desde https://nodejs.org  ^(version LTS^) y vuelve a abrir este archivo.
  pause
  exit /b 1
)

rem --- Ajustes guardados de otras veces (carpetas de llama.cpp) ---
if exist "%CFG%" for /f "usebackq tokens=1,* delims==" %%a in ("%CFG%") do set "%%a=%%b"

:motor
echo  Con que quieres usar la IA?
echo.
echo    1. Ollama
echo    2. llama.cpp  ^(llama-server^)
echo.
set "ENG="
set /p "ENG=  Escribe 1 o 2 y pulsa Intro: "
if "!ENG!"=="1" goto ollama
if "!ENG!"=="2" goto llamacpp
goto motor

rem =====================================================================
:ollama
where ollama >nul 2>&1
if errorlevel 1 (
  echo  No encuentro Ollama. Instalalo desde https://ollama.com/download y vuelve a abrir este archivo.
  pause
  exit /b 1
)
echo.
echo  Preparando Ollama...
setx OLLAMA_ORIGINS "*" >nul
set "OLLAMA_ORIGINS=*"
taskkill /f /im "ollama app.exe" >nul 2>&1
taskkill /f /im ollama.exe >nul 2>&1
timeout /t 2 /nobreak >nul
start "Ollama (no cierres esta ventana)" /min cmd /c "set OLLAMA_ORIGINS=*&& ollama serve"
set /a tries=0
:esperaOllama
timeout /t 1 /nobreak >nul
ollama list >nul 2>&1
if errorlevel 1 (
  set /a tries+=1
  if !tries! lss 20 goto esperaOllama
  echo  Ollama no arranca. Abrelo a mano y vuelve a probar.
  pause
  exit /b 1
)

:elegirOllama
echo.
echo  Modelos de Ollama instalados:
echo.
set /a n=0
for /f "skip=1 tokens=1,3,4" %%a in ('ollama list') do (
  set /a n+=1
  set "m!n!=%%a"
  echo    !n!. %%a   ^(%%b %%c^)
)
if !n!==0 (
  echo    No tienes ningun modelo. Descarga uno que vea imagenes, por ejemplo:
  echo      ollama pull qwen2.5vl:7b
  pause
  exit /b 1
)
call :pedirNumero
if not defined SEL goto elegirOllama
set "MODEL=!m%SEL%!"
echo.
echo  Cargando !MODEL! ^(puede tardar un poco la primera vez^)...
curl -s http://localhost:11434/api/generate -d "{\"model\":\"!MODEL!\",\"keep_alive\":\"60m\"}" >nul 2>&1
set "TARGET=http://localhost:11434"
set "TIPO=Ollama"
set "SERVER=Ollama"
goto tunel

rem =====================================================================
:llamacpp
rem --- donde esta llama-server.exe ---
set "LS="
if defined LLAMA_DIR if exist "!LLAMA_DIR!\llama-server.exe" set "LS=!LLAMA_DIR!\llama-server.exe"
if not defined LS for /f "delims=" %%p in ('where llama-server 2^>nul') do if not defined LS set "LS=%%p"
if not defined LS (
  echo.
  echo  No encuentro llama-server.exe.
  echo  Si no lo tienes, descarga llama.cpp para Windows desde
  echo  https://github.com/ggml-org/llama.cpp/releases  ^(un .zip "bin-win"^).
  echo.
  set /p "LLAMA_DIR=  Pega la carpeta donde esta llama-server.exe: "
  set "LLAMA_DIR=!LLAMA_DIR:"=!"
  if exist "!LLAMA_DIR!\llama-server.exe" (set "LS=!LLAMA_DIR!\llama-server.exe") else (
    echo  Ahi no esta llama-server.exe.
    pause
    goto llamacpp
  )
)
rem --- carpeta de modelos .gguf ---
if not defined MODELS_DIR goto pedirModelos
if not exist "!MODELS_DIR!" goto pedirModelos
goto listarGguf
:pedirModelos
echo.
set /p "MODELS_DIR=  Pega la carpeta donde tienes los modelos .gguf: "
set "MODELS_DIR=!MODELS_DIR:"=!"
if not exist "!MODELS_DIR!" (
  echo  Esa carpeta no existe.
  goto pedirModelos
)
:listarGguf
for %%d in ("!LS!") do set "LLAMA_DIR=%%~dpd"
if "!LLAMA_DIR:~-1!"=="\" set "LLAMA_DIR=!LLAMA_DIR:~0,-1!"
> "%CFG%" echo LLAMA_DIR=!LLAMA_DIR!
>> "%CFG%" echo MODELS_DIR=!MODELS_DIR!

echo.
echo  Modelos .gguf en !MODELS_DIR!:
echo.
set /a n=0
for /r "!MODELS_DIR!" %%f in (*.gguf) do (
  set "fn=%%~nf"
  if /i not "!fn:~0,6!"=="mmproj" (
    set /a n+=1
    set "m!n!=%%f"
    set "sz=000000%%~zf"
    set "mb=!sz:~0,-6!"
    for /f "tokens=* delims=0" %%z in ("!mb!") do set "mb=%%z"
    if not defined mb set "mb=0"
    echo    !n!. %%~nxf   ^(!mb! MB^)
  )
)
if !n!==0 (
  echo    No hay ningun .gguf en esa carpeta.
  set "MODELS_DIR="
  goto pedirModelos
)
call :pedirNumero
if not defined SEL goto listarGguf
set "MPATH=!m%SEL%!"
for %%f in ("!MPATH!") do (set "MODEL=%%~nf" & set "MDIR=%%~dpf")

rem --- proyector de vision (mmproj) en la misma carpeta, para leer fotos ---
set "MMPROJ="
set /a k=0
for %%g in ("!MDIR!*mmproj*.gguf") do (
  set /a k+=1
  set "p!k!=%%g"
)
if !k!==1 set "MMPROJ=!p1!"
if !k! gtr 1 (
  echo.
  echo  Hay varios archivos mmproj ^(para ver imagenes^):
  for /l %%i in (1,1,!k!) do for %%g in ("!p%%i!") do echo    %%i. %%~nxg
  set "SELP="
  set /p "SELP=  Elige uno: "
  for %%i in (!SELP!) do if defined p%%i set "MMPROJ=!p%%i!"
)
set "VISION="
if defined MMPROJ (
  set "VISION=--mmproj "!MMPROJ!""
  for %%g in ("!MMPROJ!") do echo  Vision activada con %%~nxg
) else (
  echo.
  echo  Aviso: no hay archivo mmproj junto al modelo, asi que no podra ver fotos ni PDF escaneados.
  echo  ^(Si el PDF tiene texto, si funciona.^)
)

echo.
echo  Arrancando llama-server con !MODEL!...
start "llama-server (no cierres esta ventana)" /min "!LS!" -m "!MPATH!" !VISION! --host 127.0.0.1 --port 8080 -c 8192 -ngl 99
set /a tries=0
:esperaLlama
timeout /t 2 /nobreak >nul
curl -s -f http://127.0.0.1:8080/health >nul 2>&1
if errorlevel 1 (
  set /a tries+=1
  if !tries! lss 90 goto esperaLlama
  echo  llama-server no arranca. Mira su ventana para ver el error.
  pause
  exit /b 1
)
set "TARGET=http://127.0.0.1:8080"
set "TIPO=llama.cpp / Compatible con OpenAI"
set "SERVER=llama-server"
goto tunel

rem =====================================================================
:tunel
echo|set /p="!MODEL!"|clip
echo.
echo  ----------------------------------------------
echo   Modelo elegido: !MODEL!
echo   ^(ya esta copiado: pegalo en Scrito, en "Modelo"^)
echo.
echo   Ahora se abre easytyga. En Scrito, en
echo   "Conexion con tu IA", pon:
echo     - URL   = la "Public URL"
echo     - Clave = la "API Key"
echo     - Tipo  = !TIPO!
echo.
echo   Para apagarlo, cierra esta ventana y la de !SERVER! ^(minimizada^).
echo  ----------------------------------------------
echo.
start "" "https://drac311.github.io/scrito/#foto"
call npx -y @easytyga/cli --target !TARGET!
echo.
echo  easytyga se ha cerrado.
pause
exit /b 0

rem =====================================================================
:pedirNumero
echo.
echo  Para leer fotos y PDF escaneados usa uno que vea imagenes ^(qwen2.5vl, gemma3, llava...^).
echo.
set "SEL="
set /p "SEL=  Escribe el numero del modelo y pulsa Intro: "
if not defined SEL exit /b 0
for /f "delims=0123456789" %%x in ("!SEL!") do (set "SEL=" & exit /b 0)
if !SEL! lss 1 set "SEL="
if defined SEL if !SEL! gtr !n! set "SEL="
exit /b 0
