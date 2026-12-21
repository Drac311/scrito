@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
set "SCRITO_VER=2026-12-21"
title IA para Scrito  (version !SCRITO_VER!)
set "SELF=%~f0"
cd /d "%~dp0"
rem Los ajustes (y la clave) se guardan en tu usuario, asi no cambian aunque muevas o vuelvas a descargar este archivo
set "CFGDIR=%APPDATA%\Scrito"
if not exist "%CFGDIR%" mkdir "%CFGDIR%" >nul 2>&1
set "CFG=%CFGDIR%\scrito-ia.cfg"
if not exist "%CFG%" if exist "%~dp0scrito-ia.cfg" copy /y "%~dp0scrito-ia.cfg" "%CFG%" >nul

echo.
echo  ==============================================
echo     IA local para Scrito  (con ngrok)   v!SCRITO_VER!
echo  ==============================================
echo.

if exist "%CFG%" for /f "usebackq tokens=1,* delims==" %%a in ("%CFG%") do set "%%a=%%b"

rem --- ngrok: instalado y con tu authtoken ---
call :buscarNgrok
if not defined NG (
  echo  No encuentro ngrok.
  where winget >nul 2>&1
  if not errorlevel 1 (
    set "INST="
    set /p "INST=  Lo instalo ahora con winget? (S/N): "
    if /i "!INST!"=="S" (
      winget install --id ngrok.ngrok -e --accept-source-agreements --accept-package-agreements
      call :buscarNgrok
    )
  )
)
if not defined NG (
  echo  Descargalo de https://ngrok.com/download , descomprime ngrok.exe junto a este archivo y vuelve a abrirlo.
  call :pausa
  exit /b 1
)
rem --- authtoken de ngrok: se le pregunta a ngrok donde tiene su configuracion ---
set "NGCFG="
if defined NGROK_OK set "NGCFG=1"
if defined NGROK_AUTHTOKEN set "NGCFG=1"
if not defined NGCFG (
  "!NG!" config check > "%TEMP%\scrito-ngchk.txt" 2>&1
  for /f "usebackq tokens=*" %%l in ("%TEMP%\scrito-ngchk.txt") do (
    set "line=%%l"
    if not "!line:file at =!"=="!line!" (
      set "ngyml=!line:*file at =!"
      if exist "!ngyml!" findstr /i "authtoken" "!ngyml!" >nul 2>&1
      if exist "!ngyml!" if not errorlevel 1 set "NGCFG=1"
    )
  )
)
if not defined NGCFG for %%c in ("%LOCALAPPDATA%\ngrok\ngrok.yml" "%APPDATA%\ngrok\ngrok.yml" "%USERPROFILE%\.config\ngrok\ngrok.yml" "%USERPROFILE%\.ngrok2\ngrok.yml") do (
  if exist "%%~c" findstr /i "authtoken" "%%~c" >nul 2>&1
  if exist "%%~c" if not errorlevel 1 set "NGCFG=1"
)
if not defined NGCFG for /d %%k in ("%LOCALAPPDATA%\Packages\*ngrok*") do (
  if exist "%%~k\LocalCache\Local\ngrok\ngrok.yml" findstr /i "authtoken" "%%~k\LocalCache\Local\ngrok\ngrok.yml" >nul 2>&1
  if exist "%%~k\LocalCache\Local\ngrok\ngrok.yml" if not errorlevel 1 set "NGCFG=1"
)
if not defined NGCFG (
  echo.
  echo  No encuentro tu authtoken de ngrok.
  echo  Si no lo has puesto nunca, copialo de https://dashboard.ngrok.com/get-started/your-authtoken
  echo  y pegalo aqui. Si ya lo tienes puesto, pulsa Intro sin escribir nada.
  set "TOK="
  set /p "TOK=  Authtoken: "
  if defined TOK "!NG!" config add-authtoken !TOK!
)
set "NGROK_OK=1"

rem --- Node.js: hace falta para la cola de turnos y la proteccion de la clave ---
set "NODE="
for /f "delims=" %%p in ('where node 2^>nul') do if not defined NODE set "NODE=%%p"
if not defined NODE if exist "%ProgramFiles%\nodejs\node.exe" set "NODE=%ProgramFiles%\nodejs\node.exe"
if not defined NODE (
  echo.
  echo  Falta Node.js, que hace la cola de turnos y protege tu clave.
  where winget >nul 2>&1
  if not errorlevel 1 (
    set "INST="
    set /p "INST=  Lo instalo ahora con winget? (S/N): "
    if /i "!INST!"=="S" winget install --id OpenJS.NodeJS.LTS -e --accept-source-agreements --accept-package-agreements
  )
  if exist "%ProgramFiles%\nodejs\node.exe" set "NODE=%ProgramFiles%\nodejs\node.exe"
)
if not defined NODE (
  echo  Instala Node.js desde https://nodejs.org ^(version LTS^) y vuelve a abrir este archivo.
  call :pausa
  exit /b 1
)

rem --- clave propia para que solo tu Scrito pueda usar tu IA ---
if not defined SCRITO_KEY for /f "delims=" %%k in ('powershell -NoProfile -Command "[guid]::NewGuid().ToString('N')"') do set "SCRITO_KEY=sk_%%k"
call :guardarCfg

rem =====================================================================
rem  1. Ollama: si esta instalado, se arranca aceptando peticiones de la web
rem =====================================================================
set "HAS_OLLAMA="
where ollama >nul 2>&1
if not errorlevel 1 (
  set "HAS_OLLAMA=1"
  echo  Preparando Ollama...
  setx OLLAMA_ORIGINS "*" >nul
  set "OLLAMA_ORIGINS=*"
  taskkill /f /im "ollama app.exe" >nul 2>&1
  taskkill /f /im ollama.exe >nul 2>&1
  timeout /t 2 /nobreak >nul
  start "Ollama (no cierres esta ventana)" /min cmd /c "set OLLAMA_ORIGINS=*&& ollama serve"
  set /a tries=0
  call :esperaOllama
)

rem --- si lo vuelve a abrir el lanzador (tras actualizar), se usa el mismo modelo sin preguntar ---
if defined SCRITO_AUTO if defined LAST_MODEL (
  set "KIND=!LAST_KIND!"
  set "MODEL=!LAST_MODEL!"
  echo  Volviendo a abrir con el mismo modelo: !LAST_MODEL!
  if "!LAST_KIND!"=="ollama" if defined HAS_OLLAMA goto usarOllama
  if not "!LAST_KIND!"=="ollama" if exist "!LAST_MODEL!" goto usarGguf
)

rem =====================================================================
rem  2. Lista unica: modelos de Ollama + archivos .gguf que encuentre en el PC
rem =====================================================================
echo  Buscando modelos en tu PC...
set /a n=0
set /a nO=0
if defined HAS_OLLAMA (
  for /f "skip=1 tokens=1,3,4" %%a in ('ollama list 2^>nul') do call :addOllama "%%a" "%%b %%c"
)

rem Carpetas donde se suelen guardar los .gguf
set "R1=%USERPROFILE%\.lmstudio\models"
set "R2=%USERPROFILE%\.cache\lm-studio\models"
set "R3=%LOCALAPPDATA%\llama.cpp"
set "R4=%USERPROFILE%\.cache\huggingface\hub"
set "R5=%USERPROFILE%\models"
set "R6=%USERPROFILE%\llama.cpp"
set "R7=C:\llama.cpp"
set "R8=C:\models"
set "R9=%USERPROFILE%\Downloads"
set "R10=%USERPROFILE%\Desktop"
set "R11=%USERPROFILE%\Documents"
set "R12=%USERPROFILE%\OneDrive\Escritorio"
set "R13=%USERPROFILE%\OneDrive\Documentos"
set "R14=%USERPROFILE%\jan\models"
set "R15=%LOCALAPPDATA%\nomic.ai\GPT4All"
set "R16=%~dp0"
set "R17=!EXTRA_DIR!"
for /l %%r in (1,1,17) do (
  set "root=!R%%r!"
  if defined root if exist "!root!\" (
    pushd "!root!"
    for /r %%f in (*.gguf) do call :addGguf "%%~ff" "%%~nf" "%%~dpf" "%%~zf"
    popd
  )
)

:lista
echo.
if !n!==0 (
  echo  No he encontrado ningun modelo.
  echo   - Con Ollama:   ollama pull qwen2.5vl:7b
  echo   - Con llama.cpp: si tus .gguf estan en otra carpeta, pegala aqui.
  echo.
  set "EXTRA_DIR="
  set /p "EXTRA_DIR=  Carpeta con tus .gguf (o Intro para salir): "
  if not defined EXTRA_DIR exit /b 1
  set "EXTRA_DIR=!EXTRA_DIR:"=!"
  call :guardarCfg
  echo  Vuelve a abrir este archivo.
  call :pausa
  exit /b 0
)
echo  Modelos disponibles:
echo.
for /l %%i in (1,1,!n!) do echo    %%i. !d%%i!
echo.
echo 
echo  Si falta alguno de tus .gguf, escribe  C  para indicar otra carpeta.
echo.
set "SEL="
set /p "SEL=  Escribe el numero del modelo y pulsa Intro: "
if /i "!SEL!"=="C" (
  set /p "EXTRA_DIR=  Carpeta con tus .gguf: "
  set "EXTRA_DIR=!EXTRA_DIR:"=!"
  call :guardarCfg
  echo  Guardado. Vuelve a abrir este archivo para verlos.
  call :pausa
  exit /b 0
)
if not defined SEL goto lista
for /f "delims=0123456789" %%x in ("!SEL!") do goto lista
if !SEL! lss 1 goto lista
if !SEL! gtr !n! goto lista
set "KIND=!k%SEL%!"
set "MODEL=!m%SEL%!"
set "LAST_KIND=!KIND!"
set "LAST_MODEL=!MODEL!"
set "LAST_MMPROJ="
call :guardarCfg
if "!KIND!"=="ollama" goto usarOllama
goto usarGguf

rem =====================================================================
:usarOllama
echo.
echo  Cargando !MODEL! en Ollama ^(puede tardar un poco la primera vez^)...
curl -s http://localhost:11434/api/generate -d "{\"model\":\"!MODEL!\",\"keep_alive\":\"60m\"}" >nul 2>&1
set "TARGET=http://localhost:11434"
set "SERVER=Ollama"
set "BACK_HEALTH=http://127.0.0.1:11434/api/version"
set "SHOWNAME=!MODEL!"
goto tunel

rem =====================================================================
:usarGguf
call :buscarLlama
if not defined LS (
  echo.
  echo  Para usar archivos .gguf hace falta llama.cpp ^(llama-server^) y no lo encuentro.
  where winget >nul 2>&1
  if not errorlevel 1 (
    set "INST="
    set /p "INST=  Lo instalo ahora con winget? (S/N): "
    if /i "!INST!"=="S" (
      winget install --id ggml.llamacpp -e --accept-source-agreements --accept-package-agreements
      call :buscarLlama
    )
  )
)
if not defined LS (
  echo.
  echo  Descargalo de https://github.com/ggml-org/llama.cpp/releases  ^(un .zip "bin-win"^),
  echo  descomprimelo en tu carpeta de usuario o en Descargas y vuelve a abrir este archivo.
  call :pausa
  exit /b 1
)
call :guardarCfg
for %%f in ("!MODEL!") do (set "SHOWNAME=%%~nf" & set "MDIR=%%~dpf")

rem --- proyector de vision (mmproj): en la carpeta del modelo o en las de encima ---
set "MMPROJ="
if defined SCRITO_AUTO if defined LAST_MMPROJ if exist "!LAST_MMPROJ!" set "MMPROJ=!LAST_MMPROJ!"
if defined MMPROJ goto conMmproj
set /a pk=0
for %%u in ("!MDIR!." "!MDIR!.." "!MDIR!..\..") do if !pk!==0 for %%g in ("%%~fu\*mmproj*.gguf") do (
  set /a pk+=1
  set "p!pk!=%%~fg"
)
if !pk!==1 set "MMPROJ=!p1!"
if !pk! gtr 1 (
  echo.
  echo  Hay varios archivos mmproj ^(para ver imagenes^):
  for /l %%i in (1,1,!pk!) do for %%g in ("!p%%i!") do echo    %%i. %%~nxg
  set "SELP="
  if not defined SCRITO_AUTO set /p "SELP=  Elige uno (Intro = el 1): "
  if not defined SELP set "SELP=1"
  for %%i in (!SELP!) do if defined p%%i set "MMPROJ=!p%%i!"
)
rem --- si no esta, se busca en Hugging Face y se descarga (solo la parte de vision) ---
if not defined MMPROJ (
  echo.
  echo  Este modelo no tiene a su lado la parte que le deja ver imagenes ^(mmproj^).
  echo  La busco en Hugging Face y la descargo ^(suele ocupar 0,5-1,5 GB, solo la primera vez^)...
  call :bajarMmproj ""
)
if not defined MMPROJ (
  echo.
  echo  No la he encontrado sola. Si sabes de que repositorio de Hugging Face es el modelo
  echo  ^(por ejemplo unsloth/Qwen4-35B-A3B-GGUF^), pegalo aqui. Intro para seguir sin imagenes.
  set "REPO="
  if not defined SCRITO_AUTO set /p "REPO=  Repositorio: "
  if defined REPO call :bajarMmproj "!REPO!"
)
:conMmproj
set "LAST_MMPROJ=!MMPROJ!"
call :guardarCfg
set "VISION="
if defined MMPROJ (
  set "VISION=--mmproj "!MMPROJ!""
  for %%g in ("!MMPROJ!") do echo  Vision activada con %%~nxg
) else (
  echo.
  echo  Aviso: sin mmproj no podra ver fotos ni PDF escaneados ^(los PDF con texto si funcionan^).
)
echo.
echo  Arrancando llama-server con !SHOWNAME!...
set "SERVER=llama-server"
set "BACK_HEALTH=http://127.0.0.1:8080/health"
call :arrancarLlama
if errorlevel 1 (
  echo  llama-server no arranca. Mira su ventana para ver el error.
  call :pausa
  exit /b 1
)
set "TARGET=http://127.0.0.1:8080"
goto tunel

rem =====================================================================
:tunel
echo.
echo  Abriendo la cola de turnos...
rem --- la puerta: cola de turnos + proteccion contra quien pruebe claves (lee TARGET y SCRITO_KEY de aqui) ---
set "PUERTA=%CFGDIR%\puerta.js"
set "PUERTA_PID=%CFGDIR%\puerta.pid"
set "PUERTA_PORT=8787"
set "BATF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(Get-Content -LiteralPath $env:BATF -Raw) -split '\n#JS-START#\r?\n'; [IO.File]::WriteAllText($env:PUERTA, $s[$s.Length-1].Trim())"
set "BACK_TARGET=!TARGET!"
call :arrancarPuerta
if errorlevel 1 (
  echo  La cola de turnos no arranca. Mira su ventana para ver el error.
  call :pausa
  exit /b 1
)
set "TARGET=http://127.0.0.1:8787"
echo.
echo  Abriendo el tunel de ngrok...
set "POL=%TEMP%\scrito-ngrok-policy.yml"
call :escribirPolitica
set "HOSTH=!TARGET:http://=!"
call :arrancarNgrok
if not defined URL (
  echo  ngrok no arranca. Mira su ventana para ver el error.
  call :pausa
  exit /b 1
)
if defined NGROK_URL if /i not "!URL!"=="!NGROK_URL!" echo  Aviso: ngrok te ha dado otra direccion distinta de la de siempre.
set "NGROK_URL=!URL!"
call :guardarCfg
echo|set /p="!URL!"|clip
echo.
echo  ----------------------------------------------
echo   Todo listo.
echo     Modelo: !SHOWNAME!   ^(con !SERVER!^)
echo     URL:    !URL!
if defined PROTEGIDO echo     Clave:  !SCRITO_KEY!
echo.
echo   La URL y la clave son siempre las mismas: si ya las pusiste en
echo   Scrito ^(tambien en el movil^), no tienes que volver a cambiarlas.
echo   Scrito se abre ya con la URL y la clave puestas.
echo   Si usas otro navegador o el movil, copialas en
echo   "Conexion con tu IA" ^(la URL ya esta copiada^).
echo  ----------------------------------------------
echo.
if not defined SCRITO_AUTO if defined PROTEGIDO (start "" "https://drac311.github.io/scrito/?ai=!URL!&k=!SCRITO_KEY!#foto")
if not defined SCRITO_AUTO if not defined PROTEGIDO start "" "https://drac311.github.io/scrito/?ai=!URL!#foto"
echo  Si varias personas piden tareas a la vez, van por turnos.
echo  Deja esta ventana abierta mientras uses Scrito.
echo.
echo  Esta ventana vigila que todo siga abierto:
echo    - si algo se cierra o deja de responder, lo vuelve a abrir solo;
echo    - tras 20 minutos sin que nadie lo use, lo reinicia todo para que no se quede colgado
if defined SCRITO_LAUNCHER echo      y, si hay una version nueva en GitHub, se actualiza sola;
echo    - mientras este abierta, el PC no se suspende.
echo  Cuando acabes, pulsa A aqui para apagarlo todo.
echo.
call :despierto
set /a IDLE_MAX=1200
:vigilar
choice /c AX /n /t 30 /d X >nul
if errorlevel 2 goto vigilarRevisa
goto apagar
:vigilarRevisa
set "PING="
for /f "tokens=1,2" %%a in ('powershell -NoProfile -Command "try{$p=Invoke-RestMethod http://127.0.0.1:8787/scrito/ping -TimeoutSec 8; ''+$p.idle+' '+($p.trabajando+$p.cola)}catch{}" 2^>nul') do (set "PING=%%a" & set "BUSY=%%b")
if not defined PING (
  echo  [!time:~0,5!] La cola no responde: la vuelvo a abrir.
  call :arrancarPuerta
  goto vigilar
)
if "!BUSY!"=="0" (
  curl -s -f -m 15 !BACK_HEALTH! >nul 2>&1
  if errorlevel 1 (
    echo  [!time:~0,5!] !SERVER! no responde: lo reinicio.
    call :arrancarIA
    goto vigilar
  )
)
call :ngrokVivo
if not defined NGV (
  echo  [!time:~0,5!] El tunel de ngrok se ha caido: lo vuelvo a abrir.
  call :arrancarNgrok
  if defined URL set "NGROK_URL=!URL!"
  goto vigilar
)
if "!BUSY!"=="0" if !PING! geq !IDLE_MAX! (
  call :hayVersion
  if defined NUEVA (
    echo  [!time:~0,5!] Hay una version nueva del servidor en GitHub: la instalo y lo vuelvo a abrir...
    call :apagarTodo
    exit /b 3
  )
  echo  [!time:~0,5!] 20 minutos sin actividad: reinicio todo para que siga fresco...
  call :arrancarIA
  call :arrancarPuerta
  call :arrancarNgrok
  if defined URL set "NGROK_URL=!URL!"
  if defined URL (echo  [!time:~0,5!] Listo otra vez. Misma URL y misma clave.) else (echo  [!time:~0,5!] ngrok no ha vuelto; lo intento en el siguiente repaso.)
)
goto vigilar

:apagar
call :apagarTodo
echo  Apagado.
timeout /t 2 /nobreak >nul
exit /b 0

:apagarTodo
taskkill /f /im ngrok.exe >nul 2>&1
taskkill /f /im llama-server.exe >nul 2>&1
if exist "%PUERTA_PID%" for /f %%i in ('type "%PUERTA_PID%"') do taskkill /f /pid %%i >nul 2>&1
if exist "%CFGDIR%\despierto.pid" for /f %%i in ('type "%CFGDIR%\despierto.pid"') do taskkill /f /pid %%i >nul 2>&1
if "!SERVER!"=="Ollama" taskkill /f /im ollama.exe >nul 2>&1
exit /b 0

:pausa
if not defined SCRITO_AUTO pause
exit /b 0

:hayVersion
rem Solo si lo abrio el lanzador: compara este archivo con el que hay en GitHub
set "NUEVA="
if not defined SCRITO_LAUNCHER exit /b 0
set "NV=%TEMP%\scrito-servidor-nuevo.bat"
del "!NV!" >nul 2>&1
curl -fsSL --max-time 40 -o "!NV!" "https://raw.githubusercontent.com/Drac311/scrito/main/herramientas/Abrir%%20IA%%20para%%20Scrito.bat?t=!random!!random!" >nul 2>&1
if not exist "!NV!" exit /b 0
findstr /c:"SCRITO_VER=" "!NV!" >nul 2>&1 || exit /b 0
fc /b "!SELF!" "!NV!" >nul 2>&1 || set "NUEVA=1"
exit /b 0

rem =====================================================================
rem  Piezas que se pueden volver a arrancar (las usa la vigilancia)
rem =====================================================================
:arrancarIA
if "!SERVER!"=="Ollama" (call :arrancarOllama) else (call :arrancarLlama)
exit /b

:arrancarOllama
taskkill /f /im "ollama app.exe" >nul 2>&1
taskkill /f /im ollama.exe >nul 2>&1
timeout /t 2 /nobreak >nul
start "Ollama (no cierres esta ventana)" /min cmd /c "set OLLAMA_ORIGINS=*&& ollama serve"
set /a tries=0
call :esperaOllama
curl -s http://localhost:11434/api/generate -d "{\"model\":\"!MODEL!\",\"keep_alive\":\"60m\"}" >nul 2>&1
exit /b 0

:arrancarLlama
taskkill /f /im llama-server.exe >nul 2>&1
timeout /t 1 /nobreak >nul
start "llama-server (no cierres esta ventana)" /min "!LS!" -m "!MODEL!" !VISION! --host 127.0.0.1 --port 8080 -c 16384 -ngl 99 --jinja
set /a tries=0
:esperaLlama
timeout /t 2 /nobreak >nul
curl -s -f http://127.0.0.1:8080/health >nul 2>&1
if not errorlevel 1 exit /b 0
set /a tries+=1
if !tries! lss 90 goto esperaLlama
exit /b 1

:arrancarPuerta
if exist "%PUERTA_PID%" for /f %%i in ('type "%PUERTA_PID%"') do taskkill /f /pid %%i >nul 2>&1
set "TARGET=!BACK_TARGET!"
start "Cola de Scrito (no cierres esta ventana)" /min "!NODE!" "%PUERTA%"
set "TARGET=http://127.0.0.1:8787"
set /a tries=0
:esperaPuerta
timeout /t 1 /nobreak >nul
curl -s -f http://127.0.0.1:8787/scrito/ping >nul 2>&1
if not errorlevel 1 exit /b 0
set /a tries+=1
if !tries! lss 15 goto esperaPuerta
exit /b 1

:arrancarNgrok
rem Primero con la direccion de siempre y la proteccion con clave; si la cuenta no lo admite, sin ellas
taskkill /f /im ngrok.exe >nul 2>&1
set "URLARG="
if defined NGROK_URL set "URLARG=--url=!NGROK_URL!"
start "ngrok (no cierres esta ventana)" /min "!NG!" http !TARGET! --host-header=!HOSTH! !URLARG! --traffic-policy-file "%POL%"
call :urlNgrok
if not defined URL if defined URLARG (
  taskkill /f /im ngrok.exe >nul 2>&1
  start "ngrok (no cierres esta ventana)" /min "!NG!" http !TARGET! --host-header=!HOSTH! --traffic-policy-file "%POL%"
  call :urlNgrok
)
set "PROTEGIDO=1"
if not defined URL (
  echo  ngrok no acepta la proteccion con clave en tu cuenta; lo abro sin ella.
  taskkill /f /im ngrok.exe >nul 2>&1
  start "ngrok (no cierres esta ventana)" /min "!NG!" http !TARGET! --host-header=!HOSTH! !URLARG!
  set "PROTEGIDO="
  call :urlNgrok
)
exit /b 0

:ngrokVivo
rem El tunel esta vivo si ngrok tiene la URL y, desde fuera, contesta (OPTIONS no cuenta como actividad)
set "NGV="
set "NGC="
tasklist /fi "imagename eq ngrok.exe" 2>nul | find /i "ngrok.exe" >nul || exit /b 0
for /f %%c in ('curl -s -o nul -m 15 -w "%%{http_code}" -X OPTIONS -H "ngrok-skip-browser-warning: 1" -H "Origin: https://drac311.github.io" "!NGROK_URL!/v1/models" 2^>nul') do set "NGC=%%c"
if "!NGC!"=="204" set "NGV=1"
if "!NGC!"=="200" set "NGV=1"
exit /b 0

:despierto
rem Mientras la ventana este abierta, Windows no se suspende (se quita al apagar)
if exist "%CFGDIR%\despierto.pid" for /f %%i in ('type "%CFGDIR%\despierto.pid"') do taskkill /f /pid %%i >nul 2>&1
start "" /min powershell -NoProfile -WindowStyle Hidden -EncodedCommand JABzAGkAZwA9ACcAWwBEAGwAbABJAG0AcABvAHIAdAAoACIAawBlAHIAbgBlAGwAMwAyAC4AZABsAGwAIgApAF0AIABwAHUAYgBsAGkAYwAgAHMAdABhAHQAaQBjACAAZQB4AHQAZQByAG4AIAB1AGkAbgB0ACAAUwBlAHQAVABoAHIAZQBhAGQARQB4AGUAYwB1AHQAaQBvAG4AUwB0AGEAdABlACgAdQBpAG4AdAAgAGYAKQA7ACcACgAkAGsAPQBBAGQAZAAtAFQAeQBwAGUAIAAtAE0AZQBtAGIAZQByAEQAZQBmAGkAbgBpAHQAaQBvAG4AIAAkAHMAaQBnACAALQBOAGEAbQBlACAARABlAHMAcABpAGUAcgB0AG8AIAAtAE4AYQBtAGUAcwBwAGEAYwBlACAAUwBjAHIAaQB0AG8AIAAtAFAAYQBzAHMAVABoAHIAdQAKAFMAZQB0AC0AQwBvAG4AdABlAG4AdAAgAC0ATABpAHQAZQByAGEAbABQAGEAdABoACAAKABKAG8AaQBuAC0AUABhAHQAaAAgACQAZQBuAHYAOgBDAEYARwBEAEkAUgAgACcAZABlAHMAcABpAGUAcgB0AG8ALgBwAGkAZAAnACkAIAAtAFYAYQBsAHUAZQAgACQAUABJAEQACgB3AGgAaQBsAGUAKAAkAHQAcgB1AGUAKQB7ACAAWwB2AG8AaQBkAF0AJABrADoAOgBTAGUAdABUAGgAcgBlAGEAZABFAHgAZQBjAHUAdABpAG8AbgBTAHQAYQB0AGUAKAAwAHgAOAAwADAAMAAwADAAMAAxACkAOwAgAFMAdABhAHIAdAAtAFMAbABlAGUAcAAgAC0AUwBlAGMAbwBuAGQAcwAgADUAMAAgAH0A
exit /b 0

rem =====================================================================
:esperaOllama
timeout /t 1 /nobreak >nul
ollama list >nul 2>&1
if errorlevel 1 (
  set /a tries+=1
  if !tries! lss 20 goto esperaOllama
)
exit /b 0

:buscarLlama
set "LS="
if defined LLAMA_EXE if exist "!LLAMA_EXE!" set "LS=!LLAMA_EXE!"
if not defined LS for /f "delims=" %%p in ('where llama-server 2^>nul') do if not defined LS set "LS=%%p"
if not defined LS if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\llama-server.exe" set "LS=%LOCALAPPDATA%\Microsoft\WinGet\Links\llama-server.exe"
if not defined LS for %%R in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages" "%USERPROFILE%\llama.cpp" "C:\llama.cpp" "%USERPROFILE%\Downloads" "%USERPROFILE%\Desktop" "%USERPROFILE%\Documents" "%ProgramFiles%" "%~dp0") do (
  if not defined LS if exist "%%~R" for /f "delims=" %%p in ('where /r "%%~R" llama-server.exe 2^>nul') do if not defined LS set "LS=%%p"
)
if defined LS set "LLAMA_EXE=!LS!"
exit /b 0

:guardarCfg
> "%CFG%" echo LLAMA_EXE=!LLAMA_EXE!
>> "%CFG%" echo EXTRA_DIR=!EXTRA_DIR!
>> "%CFG%" echo SCRITO_KEY=!SCRITO_KEY!
>> "%CFG%" echo NGROK_OK=!NGROK_OK!
>> "%CFG%" echo NGROK_URL=!NGROK_URL!
>> "%CFG%" echo LAST_KIND=!LAST_KIND!
>> "%CFG%" echo LAST_MODEL=!LAST_MODEL!
>> "%CFG%" echo LAST_MMPROJ=!LAST_MMPROJ!
exit /b 0

:buscarNgrok
set "NG="
for /f "delims=" %%p in ('where ngrok 2^>nul') do if not defined NG set "NG=%%p"
if not defined NG if exist "%~dp0ngrok.exe" set "NG=%~dp0ngrok.exe"
if not defined NG if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\ngrok.exe" set "NG=%LOCALAPPDATA%\Microsoft\WinGet\Links\ngrok.exe"
if not defined NG for %%R in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages" "%USERPROFILE%\Downloads" "%USERPROFILE%\Desktop") do (
  if not defined NG if exist "%%~R" for /f "delims=" %%p in ('where /r "%%~R" ngrok.exe 2^>nul') do if not defined NG set "NG=%%p"
)
exit /b 0

:urlNgrok
set "URL="
set /a tries=0
:urlNgrok2
timeout /t 1 /nobreak >nul
for /f "delims=" %%u in ('powershell -NoProfile -Command "try{(@((Invoke-RestMethod http://127.0.0.1:4040/api/tunnels).tunnels.public_url) -like 'https*')[0]}catch{}" 2^>nul') do set "URL=%%u"
if defined URL exit /b 0
set /a tries+=1
if !tries! lss 15 goto urlNgrok2
exit /b 0


:escribirPolitica
rem (sin expansion retrasada: la politica lleva signos de exclamacion)
setlocal DisableDelayedExpansion
> "%POL%" echo on_http_request:
>> "%POL%" echo   - expressions: ["req.method == 'OPTIONS'"]
>> "%POL%" echo     actions:
>> "%POL%" echo       - type: custom-response
>> "%POL%" echo         config:
>> "%POL%" echo           status_code: 204
>> "%POL%" echo           headers:
>> "%POL%" echo             access-control-allow-origin: "*"
>> "%POL%" echo             access-control-allow-methods: "GET, POST, PUT, DELETE, OPTIONS"
>> "%POL%" echo             access-control-allow-headers: "authorization, content-type, ngrok-skip-browser-warning"
>> "%POL%" echo             access-control-max-age: "86400"
>> "%POL%" echo   - expressions: ["!('authorization' in req.headers) || req.headers['authorization'][0] != 'Bearer %SCRITO_KEY%'"]
>> "%POL%" echo     actions:
>> "%POL%" echo       - type: rate-limit
>> "%POL%" echo         config:
>> "%POL%" echo           name: claves-incorrectas
>> "%POL%" echo           algorithm: sliding_window
>> "%POL%" echo           capacity: 10
>> "%POL%" echo           rate: "15m"
>> "%POL%" echo           bucket_key:
>> "%POL%" echo             - conn.client_ip
>> "%POL%" echo       - type: custom-response
>> "%POL%" echo         config:
>> "%POL%" echo           status_code: 401
>> "%POL%" echo           body: "Clave incorrecta"
>> "%POL%" echo           headers:
>> "%POL%" echo             access-control-allow-origin: "*"
>> "%POL%" echo             content-type: "text/plain"
>> "%POL%" echo on_http_response:
>> "%POL%" echo   - actions:
>> "%POL%" echo       - type: remove-headers
>> "%POL%" echo         config:
>> "%POL%" echo           headers: ["access-control-allow-origin"]
>> "%POL%" echo       - type: add-headers
>> "%POL%" echo         config:
>> "%POL%" echo           headers:
>> "%POL%" echo             access-control-allow-origin: "*"
endlocal
exit /b 0


rem =====================================================================
rem  Anadir un modelo de Ollama a la lista (y ver si entiende imagenes)
:addOllama
set /a n+=1
set /a nO+=1
set "k!n!=ollama"
set "m!n!=%~1"
set "vis="
ollama show "%~1" 2>nul | findstr /i /c:"vision" >nul && set "vis=, ve imagenes"
set "d!n!=%~1   [Ollama, %~2!vis!]"
exit /b 0

rem  Anadir un .gguf: junta los modelos partidos en varios archivos,
rem  quita repetidos y lo que no es un modelo de texto (imagen, video, codificadores...)
:addGguf
set "fp=%~1"
set "fn=%~2"
set "fd=%~3"
if /i "!fn:~0,6!"=="mmproj" exit /b 0
if /i "!fn:~0,10!"=="ggml-vocab" exit /b 0
echo !fn!| findstr /i "flux chroma z_image sdxl sd3 sd_ stable-diffusion vae clip t5xxl umt5 unet lora controlnet wan2 hunyuan ltxv qwen-image" >nul && exit /b 0
set "base=!fn!"
set "parts="
set "tail=!fn:~-15!"
if "!tail:~0,1!"=="-" if "!tail:~6,4!"=="-of-" (
  if not "!tail:~1,5!"=="00001" exit /b 0
  set "base=!fn:~0,-15!"
  set "parts=!tail:~10,5!"
)
set /a tot=0
if defined parts (
  for %%s in ("!fd!!base!-?????-of-!parts!.gguf") do (
    call :mbOf "%%~zs"
    set /a tot+=mbv
  )
  set /a np=1!parts!-100000
) else (
  call :mbOf "%~4"
  set /a tot=mbv
)
rem repetido (mismo nombre y tamano en otra carpeta)?
set "key=!base!*!tot!"
for /l %%j in (1,1,!n!) do if /i "!key%%j!"=="!key!" exit /b 0
set "vis="
if exist "!fd!*mmproj*.gguf" set "vis=, ve imagenes"
if exist "!fd!..\*mmproj*.gguf" set "vis=, ve imagenes"
if exist "!fd!..\..\*mmproj*.gguf" set "vis=, ve imagenes"
set /a g10=tot*10/1024
set /a gi=g10/10
set /a gd=g10%%10
set /a n+=1
set "k!n!=gguf"
set "m!n!=!fp!"
set "key!n!=!key!"
if defined parts (set "d!n!=!base!  (!np! partes)   [llama.cpp, !gi!,!gd! GB!vis!]") else (set "d!n!=!base!   [llama.cpp, !gi!,!gd! GB!vis!]")
exit /b 0

rem  Tamano en MB de un archivo (sin pasarse de los numeros de 32 bits)
:mbOf
set "sz=000000%~1"
set "mbv=!sz:~0,-6!"
for /f "tokens=* delims=0" %%z in ("!mbv!") do set "mbv=%%z"
if not defined mbv set "mbv=0"
set "mbv=!mbv:~-9!"
set /a mbv=mbv*1000/1048
exit /b 0

rem  Busca el mmproj del modelo en Hugging Face y lo descarga junto al modelo
:bajarMmproj
set "REPO=%~1"
set "BATF=%~f0"
for /f "tokens=1,* delims==" %%a in ('powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(Get-Content -LiteralPath $env:BATF -Raw) -split '\n#PS-START#\r?\n'; iex (($s[$s.Length-1] -split '\n#JS-START#\r?\n')[0])"') do if "%%a"=="MMPROJ" set "MMPROJ=%%b"
exit /b 0

rem  (lo de abajo es PowerShell, lo usa :bajarMmproj; el .bat nunca llega aqui)
#PS-START#
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$d = $env:MDIR.TrimEnd('\')
$cands = @()
if ($env:REPO) { $cands += $env:REPO.Trim().Trim('/') -replace '^https?://huggingface\.co/','' }
else {
  $parts = $d.Split('\')
  foreach ($p in $parts) { if ($p -like 'models--*') { $cands += ($p.Substring(8) -replace '--','/') } }
  for ($i = $parts.Length - 1; $i -ge 1; $i--) { $cands += ($parts[$i-1] + '/' + $parts[$i]) }
}
$cands = $cands | Where-Object { $_ -match '^[\w.-]+/[\w.-]+$' } | Select-Object -Unique | Select-Object -First 10
foreach ($c in $cands) {
  try { $info = Invoke-RestMethod "https://huggingface.co/api/models/$c" -TimeoutSec 20 } catch { continue }
  $mm = @($info.siblings.rfilename | Where-Object { $_ -match 'mmproj' -and $_ -match '\.gguf$' })
  if ($mm.Count -eq 0) { continue }
  $pick = $mm | Where-Object { $_ -match 'F16' -and $_ -notmatch 'BF16' } | Select-Object -First 1
  if (-not $pick) { $pick = $mm | Where-Object { $_ -match 'BF16' } | Select-Object -First 1 }
  if (-not $pick) { $pick = $mm[0] }
  $out = Join-Path $d ([IO.Path]::GetFileName($pick))
  [Console]::Error.WriteLine("  Descargando $pick de $c ...")
  try { Invoke-WebRequest "https://huggingface.co/$c/resolve/main/$pick" -OutFile $out -UseBasicParsing } catch { [Console]::Error.WriteLine("  No se pudo descargar: $($_.Exception.Message)"); continue }
  if ((Test-Path $out) -and ((Get-Item $out).Length -gt 1000000)) { Write-Output "MMPROJ=$out"; exit }
}

#JS-START#
// Puerta de Scrito: cola de turnos y proteccion de la clave delante de tu IA local.
// La arranca «Abrir IA para Scrito.bat». No necesita instalar nada aparte de Node.js.
'use strict';
const http = require('http'), crypto = require('crypto'), fs = require('fs'), path = require('path'), dns = require('dns').promises, net = require('net'), { spawn } = require('child_process');
const TARGET = new URL(process.env.TARGET || 'http://127.0.0.1:11434');
const KEY = process.env.SCRITO_KEY || '';
const PORT = +process.env.PUERTA_PORT || 8787;
const PARALLEL = Math.max(1, +process.env.PUERTA_PARALLEL || 1); // tareas a la vez
const MAX_QUEUE = 25;                  // como mucho, personas esperando
const MAX_FAILS = 5;                   // claves incorrectas seguidas por IP...
const FAIL_WINDOW = 15 * 60e3;         // ...en 15 minutos
const BLOCK_TIME = 30 * 60e3;          // => bloqueada 30 minutos
const MAX_BODY = 60 * 1024 * 1024;     // 60 MB (fotos de la tarea)
const JOB_TIMEOUT = 15 * 60e3;         // una tarea no puede pasar de 15 minutos

if (process.env.PUERTA_PID) try { fs.writeFileSync(process.env.PUERTA_PID, String(process.pid)); } catch (e) {}
const t = () => new Date().toLocaleTimeString('es-ES');
const log = (...a) => console.log(`[${t()}]`, ...a);

/* ---------- proteccion contra fuerza bruta ---------- */
const fails = new Map(); // ip -> {n, first, until}
// ngrok añade la IP real al final de X-Forwarded-For: se usa la ultima, que el atacante no puede inventar
const ipOf = req => String(req.headers['x-forwarded-for'] || req.socket.remoteAddress || '?').split(',').pop().trim();
/* ataque repartido entre muchas IP: si hay demasiados fallos en total, solo pasan las IP que ya acertaron la clave */
const GLOBAL_FAILS = 40, trusted = new Map(); let gFails = [], lockdown = 0;
function blocked(ip) { const f = fails.get(ip); return f && f.until && f.until > Date.now() ? f.until : 0; }
function fail(ip) {
  const now = Date.now(); let f = fails.get(ip);
  if (!f || now - f.first > FAIL_WINDOW) f = { n: 0, first: now, until: 0 };
  const n2 = Date.now(); gFails = gFails.filter(x => n2 - x < FAIL_WINDOW); gFails.push(n2);
  if (gFails.length >= GLOBAL_FAILS && lockdown < n2) { lockdown = n2 + BLOCK_TIME; log('Demasiados fallos desde muchas IP: durante 30 min solo entran las IP que ya usaron la clave bien'); }
  f.n++; if (f.n >= MAX_FAILS) { f.until = now + BLOCK_TIME; log(`IP ${ip} bloqueada 30 min por ${f.n} claves incorrectas`); }
  fails.set(ip, f);
}
setInterval(() => { const now = Date.now(); for (const [ip, tt] of trusted) if (now - tt > 24 * 3600e3) trusted.delete(ip); for (const [ip, f] of fails) if ((f.until || f.first + FAIL_WINDOW) < now) fails.delete(ip); }, 60e3).unref();
function keyOk(req) {
  if (!KEY) return true;
  const got = Buffer.from(String(req.headers['authorization'] || '')), want = Buffer.from('Bearer ' + KEY);
  return got.length === want.length && crypto.timingSafeEqual(got, want); // misma duracion acierte o no
}

/* ---------- utilidades ---------- */
function cors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, content-type, ngrok-skip-browser-warning');
  res.setHeader('Access-Control-Max-Age', '86400');
  res.setHeader('Access-Control-Allow-Private-Network', 'true'); // para que el chat del PC pueda hablar con http://127.0.0.1
}
function send(res, code, msg) { if (res.headersSent) return; res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify({ error: { message: msg } })); }
function readBody(req) {
  return new Promise((ok, ko) => { const ch = []; let n = 0;
    req.on('data', c => { n += c.length; if (n > MAX_BODY) { ko(new Error('big')); req.destroy(); } else ch.push(c); });
    req.on('end', () => ok(Buffer.concat(ch))); req.on('error', ko); });
}
function upstream(method, path, body, headers) {
  return http.request({ hostname: TARGET.hostname, port: TARGET.port || 80, path, method,
    headers: { ...headers, host: TARGET.host, ...(body ? { 'content-length': body.length } : {}) } });
}

/* ---------- herramientas para el chat: buscar en internet y leer paginas ---------- */
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36';
const ent = s => String(s).replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#x27;|&#39;/g, "'").replace(/&nbsp;/g, ' ').replace(/&#(\d+);/g, (m, n) => String.fromCharCode(+n));
const strip = s => ent(String(s).replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();
// «leer_pagina» no puede abrir direcciones de tu casa (router, la propia IA, otros PC): solo internet
function privateIp(ip) {
  if (net.isIPv4(ip)) { const [a, b] = ip.split('.').map(Number);
    return a === 10 || a === 127 || a === 0 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127) || a >= 224; }
  const v = ip.toLowerCase(); if (v.startsWith('::ffff:')) return privateIp(v.slice(7));
  return v === '::1' || v === '::' || v.startsWith('fc') || v.startsWith('fd') || v.startsWith('fe80');
}
async function checkHost(u) {
  if (!/^https?:$/.test(u.protocol)) throw new Error('La dirección tiene que empezar por http:// o https://');
  const h = u.hostname.replace(/^\[|\]$/g, ''); if (/^localhost$/i.test(h) || h.endsWith('.local')) throw new Error('Esa dirección es de tu red de casa: no se puede abrir.');
  const ips = net.isIP(h) ? [h] : (await dns.lookup(h, { all: true })).map(x => x.address);
  if (!ips.length || ips.some(privateIp)) throw new Error('Esa dirección es de tu red de casa: no se puede abrir.');
}
async function getText(url, ms = 15000, max = 3e6) {
  const ac = new AbortController(), tm = setTimeout(() => ac.abort(), ms);
  try {
    let u = new URL(url), r;
    for (let hop = 0; ; hop++) { // las redirecciones se siguen a mano, comprobando cada salto
      await checkHost(u);
      r = await fetch(u, { headers: { 'User-Agent': UA, 'Accept-Language': 'es-ES,es;q=0.9,en;q=0.8' }, signal: ac.signal, redirect: 'manual' });
      const loc = r.headers.get('location');
      if (r.status >= 300 && r.status < 400 && loc && hop < 5) { u = new URL(loc, u); continue; }
      break;
    }
    const buf = Buffer.from(await r.arrayBuffer()); return { status: r.status, type: r.headers.get('content-type') || '', url: String(u), text: buf.subarray(0, max).toString('utf8') };
  } finally { clearTimeout(tm); }
}
async function search(q, n = 6) {
  const out = [];
  try { // DuckDuckGo (version sin JavaScript)
    const r = await getText('https://html.duckduckgo.com/html/?q=' + encodeURIComponent(q) + '&kl=es-es');
    const re = /<a[^>]+class="result__a"[^>]+href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g, hits = []; let m;
    while ((m = re.exec(r.text))) hits.push({ u: m[1], t: m[2], end: re.lastIndex });
    hits.forEach((h, i) => { if (out.length >= n) return; const seg = r.text.slice(h.end, i + 1 < hits.length ? hits[i + 1].end - 400 : h.end + 3000);
      const sn = /class="result__snippet"[^>]*>([\s\S]*?)<\/(?:a|td|div)>/.exec(seg); let u = ent(h.u); const g = /[?&]uddg=([^&]+)/.exec(u); if (g) u = decodeURIComponent(g[1]); if (u.startsWith('//')) u = 'https:' + u;
      if (/^https?:/.test(u) && !/duckduckgo\.com\/y\.js/.test(u)) out.push({ title: strip(h.t), url: u, snippet: strip(sn ? sn[1] : '') }); });
  } catch (e) {}
  if (!out.length) try { // Bing (RSS) si DuckDuckGo no responde
    const r = await getText('https://www.bing.com/search?format=rss&setlang=es&q=' + encodeURIComponent(q));
    const re = /<item>[\s\S]*?<title>([\s\S]*?)<\/title>[\s\S]*?<link>([\s\S]*?)<\/link>[\s\S]*?<description>([\s\S]*?)<\/description>/g; let m;
    while ((m = re.exec(r.text)) && out.length < n) out.push({ title: strip(m[1]), url: ent(m[2]).trim(), snippet: strip(m[3]) });
  } catch (e) {}
  return out;
}
async function readPage(url, maxChars = 16000) {
  if (!/^https?:\/\//i.test(url)) throw new Error('La dirección tiene que empezar por http:// o https://');
  const r = await getText(url);
  if (!/text|html|json|xml/i.test(r.type)) return { url: r.url, title: '', text: '(No es una página de texto: ' + r.type + ')' };
  const title = strip((/<title[^>]*>([\s\S]*?)<\/title>/i.exec(r.text) || [])[1] || '');
  let h = r.text.replace(/<(script|style|noscript|svg|nav|footer|header|form|iframe)[\s\S]*?<\/\1>/gi, ' ').replace(/<!--[\s\S]*?-->/g, ' ');
  h = h.replace(/<\/(p|div|li|h\d|tr|br|section|article)>/gi, '\n').replace(/<br\s*\/?>/gi, '\n');
  const text = ent(h.replace(/<[^>]+>/g, ' ')).replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n').trim();
  return { url: r.url, title, text: text.slice(0, maxChars) + (text.length > maxChars ? '\n[…recortado]' : '') };
}

/* ---------- MCP: servidores de herramientas (locales por stdio o remotos por HTTP) ---------- */
const MCP_FILE = process.env.SCRITO_MCP || path.join(process.env.APPDATA || process.env.HOME || '.', 'Scrito', 'mcp.json');
const mcp = new Map(); // nombre -> {cfg, status, error, tools, client}
let rpcId = 1;
class StdioClient {
  constructor(cfg) { this.cfg = cfg; this.pending = new Map(); this.buf = '';
    this.p = spawn(cfg.command, cfg.args || [], { shell: process.platform === 'win32', env: { ...process.env, ...(cfg.env || {}) }, windowsHide: true });
    this.p.stdout.setEncoding('utf8'); this.p.stdout.on('data', d => { this.buf += d; let i; while ((i = this.buf.indexOf('\n')) >= 0) { const ln = this.buf.slice(0, i).trim(); this.buf = this.buf.slice(i + 1); if (ln) this.onMsg(ln); } });
    this.p.stderr.on('data', d => { this.err = String(d).slice(-400); });
    this.p.on('exit', c => { this.dead = true; for (const [, pr] of this.pending) pr.ko(new Error('El servidor MCP se ha cerrado (' + c + '). ' + (this.err || ''))); this.pending.clear(); });
    this.p.on('error', e => { this.dead = true; this.err = e.message; }); }
  onMsg(ln) { let m; try { m = JSON.parse(ln); } catch (e) { return; } if (m.id != null && this.pending.has(m.id)) { const pr = this.pending.get(m.id); this.pending.delete(m.id); m.error ? pr.ko(new Error(m.error.message || 'Error MCP')) : pr.ok(m.result); } }
  request(method, params, ms = 120000) { if (this.dead) return Promise.reject(new Error('El servidor MCP no está en marcha. ' + (this.err || ''))); const id = rpcId++;
    return new Promise((ok, ko) => { const tm = setTimeout(() => { this.pending.delete(id); ko(new Error('El servidor MCP no contesta')); }, ms); this.pending.set(id, { ok: v => { clearTimeout(tm); ok(v); }, ko: e => { clearTimeout(tm); ko(e); } });
      this.p.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n'); }); }
  notify(method, params) { if (!this.dead) this.p.stdin.write(JSON.stringify({ jsonrpc: '2.0', method, params }) + '\n'); }
  close() { try { this.p.kill(); } catch (e) {} }
}
class HttpClient {
  constructor(cfg) { this.cfg = cfg; this.sid = null; }
  async request(method, params, ms = 120000, notif = false) {
    const ac = new AbortController(), tm = setTimeout(() => ac.abort(), ms);
    try { const body = notif ? { jsonrpc: '2.0', method, params } : { jsonrpc: '2.0', id: rpcId++, method, params };
      const r = await fetch(this.cfg.url, { method: 'POST', signal: ac.signal, headers: { 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream', ...(this.sid ? { 'Mcp-Session-Id': this.sid } : {}), ...(this.cfg.headers || {}) }, body: JSON.stringify(body) });
      const sid = r.headers.get('mcp-session-id'); if (sid) this.sid = sid; if (notif) return null;
      if (!r.ok) throw new Error('El servidor MCP respondió ' + r.status);
      const t = await r.text(); let msg = null;
      if ((r.headers.get('content-type') || '').includes('event-stream')) { for (const ln of t.split('\n')) if (ln.startsWith('data:')) { try { const j = JSON.parse(ln.slice(5)); if (j.id === body.id) msg = j; } catch (e) {} } } else msg = JSON.parse(t);
      if (!msg) throw new Error('Respuesta MCP vacía'); if (msg.error) throw new Error(msg.error.message || 'Error MCP'); return msg.result;
    } finally { clearTimeout(tm); } }
  notify(method, params) { this.request(method, params, 15000, true).catch(() => {}); }
  close() {}
}
function mcpLoad() { try { return JSON.parse(fs.readFileSync(MCP_FILE, 'utf8')); } catch (e) { return { servers: [] }; } }
function mcpSave(cfg) { fs.mkdirSync(path.dirname(MCP_FILE), { recursive: true }); fs.writeFileSync(MCP_FILE, JSON.stringify(cfg, null, 2)); }
async function mcpStart(cfg) {
  const old = mcp.get(cfg.name); if (old && old.client) old.client.close();
  const e = { cfg, status: 'arrancando', tools: [], error: '' }; mcp.set(cfg.name, e);
  try { e.client = cfg.url ? new HttpClient(cfg) : new StdioClient(cfg);
    await e.client.request('initialize', { protocolVersion: '2025-03-26', capabilities: {}, clientInfo: { name: 'scrito-chat', version: '1.0' } }, 60000);
    e.client.notify('notifications/initialized', {});
    const tl = await e.client.request('tools/list', {}, 60000); e.tools = (tl && tl.tools) || []; e.status = 'listo'; log(`MCP «${cfg.name}»: ${e.tools.length} herramientas`);
  } catch (err) { e.status = 'error'; e.error = String(err.message || err).slice(0, 400); log(`MCP «${cfg.name}» falló: ${e.error}`); }
}
async function mcpStartAll() { for (const [, e] of mcp) if (e.client) e.client.close(); mcp.clear(); for (const c of mcpLoad().servers || []) if (c && c.name && c.enabled !== false) await mcpStart(c); }
const mcpInfo = () => ({ archivo: MCP_FILE, servers: (mcpLoad().servers || []).map(c => { const e = mcp.get(c.name) || {}; return { name: c.name, command: c.command, args: c.args, url: c.url, enabled: c.enabled !== false, status: c.enabled === false ? 'apagado' : e.status || 'apagado', error: e.error || '', tools: (e.tools || []).map(x => ({ name: x.name, description: x.description || '', inputSchema: x.inputSchema || { type: 'object', properties: {} } })) }; }) });
/* ---------- voz: audios con tu voz con NeuTTS Nano Spanish (Python en este PC) ---------- */
const VOZ_DIR = path.join(process.env.APPDATA || process.env.HOME || '.', 'Scrito', 'voz');
const VOZ_TOK = path.join(VOZ_DIR, 'hf_token.txt'), VOZ_PY = path.join(VOZ_DIR, 'voz.py'), VOZ_ENV = path.join(VOZ_DIR, 'env');
const WIN = process.platform === 'win32';
const VOZ = { proc: null, starting: null, jobs: new Map(), busy: 0, chain: Promise.resolve(), n: 0 };
function runCmd(cmd, args, onLine, opt = {}) {
  return new Promise(ok => {
    let p; try { p = spawn(cmd, args, { windowsHide: true, ...opt }); } catch (e) { return ok({ code: -1, out: '' }); }
    let out = ''; const eat = d => { const s = d.toString(); out += s; if (out.length > 2e5) out = out.slice(-1e5); if (onLine) s.split(/\r?\n/).forEach(l => l.trim() && onLine(l.trim())); };
    if (p.stdout) p.stdout.on('data', eat); if (p.stderr) p.stderr.on('data', eat);
    p.on('error', () => ok({ code: -1, out })); p.on('close', code => ok({ code, out }));
  });
}
const venvPy = () => WIN ? path.join(VOZ_ENV, 'Scripts', 'python.exe') : path.join(VOZ_ENV, 'bin', 'python');
async function findPython() {
  // NeuTTS necesita Python 3.11, 3.12 o 3.13
  const okv = async (cmd, pre) => { const r = await runCmd(cmd, [...pre, '-c', 'import sys;print(sys.version_info[0]*100+sys.version_info[1]);print(sys.executable)']); const [v, exe] = r.out.trim().split(/\r?\n/); return r.code === 0 && +v >= 311 && +v <= 313 ? exe.trim() : null; };
  const tries = WIN ? [['py', ['-3.12']], ['py', ['-3.13']], ['py', ['-3.11']], ['python', []], ['python3', []]] : [['python3.12', []], ['python3.13', []], ['python3.11', []], ['python3', []]];
  if (WIN) for (const v of ['312', '313', '311']) tries.push([path.join(process.env.LOCALAPPDATA || '', 'Programs', 'Python', 'Python' + v, 'python.exe'), []]);
  for (const [c, pre] of tries) { const exe = await okv(c, pre); if (exe) return exe; }
  return null;
}
async function vozSetup(say) {
  fs.mkdirSync(VOZ_DIR, { recursive: true });
  fs.writeFileSync(VOZ_PY, VOZ_SRC);
  const mark = path.join(VOZ_DIR, 'instalado-1.txt');
  if (fs.existsSync(venvPy()) && fs.existsSync(mark)) return venvPy();
  let py = await findPython();
  if (!py && WIN) {
    say('Instalando Python 3.12 en tu PC (solo la primera vez)…'); log('Voz: instalando Python 3.12 con winget');
    await runCmd('winget', ['install', '-e', '--id', 'Python.Python.3.12', '--scope', 'user', '--silent', '--accept-package-agreements', '--accept-source-agreements'], l => log('  ' + l));
    py = await findPython();
  }
  if (!py) throw new Error('Hace falta Python 3.12 en tu PC. Instálalo desde python.org y vuelve a probar.');
  if (!fs.existsSync(venvPy())) { say('Preparando la voz en tu PC (solo la primera vez)…'); const r = await runCmd(py, ['-m', 'venv', VOZ_ENV]); if (r.code !== 0) throw new Error('No se pudo preparar Python: ' + r.out.slice(-300)); }
  say('Instalando NeuTTS en tu PC (solo la primera vez, puede tardar 10 minutos)…'); log('Voz: instalando NeuTTS (pip)');
  await runCmd(venvPy(), ['-m', 'pip', 'install', '--upgrade', 'pip'], null);
  let last = 0;
  const r = await runCmd(venvPy(), ['-m', 'pip', 'install', 'neutts==1.4.1', 'huggingface_hub'], l => { log('  ' + l.slice(0, 160)); const m = /^(Collecting|Downloading|Installing collected)\s+(\S+)/.exec(l); if (m && Date.now() - last > 1500) { last = Date.now(); say('Instalando NeuTTS en tu PC: ' + m[2].replace(/-\d.*$/, '') + '… (solo la primera vez)'); } });
  if (r.code !== 0) throw new Error('No se pudo instalar NeuTTS: ' + r.out.slice(-400));
  fs.writeFileSync(mark, new Date().toISOString());
  return venvPy();
}
function vozStart(say) {
  if (VOZ.proc) return Promise.resolve(VOZ.proc);
  if (VOZ.starting) return VOZ.starting;
  VOZ.starting = (async () => {
    const py = await vozSetup(say);
    let tok = ''; try { tok = fs.readFileSync(VOZ_TOK, 'utf8').trim(); } catch (e) {}
    const env = { ...process.env, PYTHONIOENCODING: 'utf-8', PYTHONUNBUFFERED: '1', HF_HUB_DISABLE_TELEMETRY: '1' }; if (tok) env.HF_TOKEN = tok;
    const p = spawn(py, [VOZ_PY], { windowsHide: true, env, stdio: ['pipe', 'pipe', 'pipe'] });
    await new Promise((ok, ko) => {
      let buf = '', ready = false;
      p.stdout.on('data', d => { buf += d.toString(); let i; while ((i = buf.indexOf('\n')) >= 0) { const l = buf.slice(0, i).trim(); buf = buf.slice(i + 1); if (!l) continue; let m; try { m = JSON.parse(l); } catch (e) { continue; } if (m.listo) { ready = true; ok(); continue; } const j = VOZ.jobs.get(m.id); if (j) j(m); } });
      p.stderr.on('data', d => String(d).split(/\r?\n/).forEach(l => l.trim() && log('  voz: ' + l.trim().slice(0, 200))));
      p.on('error', e => { if (!ready) ko(e); });
      p.on('close', () => { VOZ.proc = null; for (const [, j] of VOZ.jobs) j({ error: 'La voz se ha cerrado de golpe. Vuelve a probar.' }); VOZ.jobs.clear(); if (!ready) ko(new Error('No se pudo arrancar la voz.')); });
    });
    VOZ.proc = p; log('Voz lista'); return p;
  })().finally(() => { VOZ.starting = null; });
  return VOZ.starting;
}
async function vozApi(req, res) {
  let b; try { b = JSON.parse((await readBody(req)).toString() || '{}'); } catch (e) { return json(res, 400, { error: { message: 'Formato incorrecto' } }); }
  if (!b.audio || !b.text) return json(res, 400, { error: { message: 'Falta el audio o el texto' } });
  if (b.hf_token) { // el token de Hugging Face se guarda solo en este PC
    if (!/^hf_[A-Za-z0-9]{20,}$/.test(String(b.hf_token).trim())) return json(res, 400, { error: { message: 'Ese token de Hugging Face no parece válido (empieza por hf_).' } });
    fs.mkdirSync(VOZ_DIR, { recursive: true }); fs.writeFileSync(VOZ_TOK, String(b.hf_token).trim());
    if (VOZ.proc) { VOZ.proc.kill(); VOZ.proc = null; }
  }
  res.writeHead(200, { 'Content-Type': 'application/x-ndjson', 'Cache-Control': 'no-cache', 'X-Accel-Buffering': 'no' });
  let gone = false; res.on('close', () => { if (!res.writableEnded) gone = true; });
  const say = m => { if (!gone) res.write(JSON.stringify({ voz_estado: m }) + '\n'); };
  const fin = o => { if (!gone) { res.write(JSON.stringify(o) + '\n'); res.end(); } };
  VOZ.busy++; lastAct = Date.now();
  if (VOZ.busy > 1) say('Esperando turno…');
  const run = async () => {
    if (gone) return;
    try {
      const p = await vozStart(say); const id = 'v' + (++VOZ.n);
      const r = await new Promise(ok => { VOZ.jobs.set(id, m => { if (m.estado) { say(m.estado); return; } VOZ.jobs.delete(id); ok(m); }); p.stdin.write(JSON.stringify({ id, audio: b.audio, text: String(b.text) }) + '\n'); });
      if (r.error) fin({ error: { message: r.error, code: r.code || '' } }); else fin({ audio: r.wav, ref_text: r.ref_text });
    } catch (e) { fin({ error: { message: String(e.message || e).slice(0, 600) } }); }
  };
  VOZ.chain = VOZ.chain.then(run).finally(() => { VOZ.busy--; lastAct = Date.now(); });
}
const VOZ_SRC = String.raw`# Voz de Scrito: crea audios con tu voz usando NeuTTS Nano Spanish (todo en tu PC).
# Lo arranca la puerta (puerta.js). Recibe trabajos por la entrada estandar, una linea JSON cada uno,
# y contesta por la salida estandar con lineas JSON: {"id","estado"} mientras trabaja y {"id","wav"} o {"id","error"} al final.
import sys, os, io, re, json, base64, hashlib, tempfile, traceback

OUT = os.fdopen(os.dup(1), 'w', encoding='utf-8', buffering=1)
sys.stdout = sys.stderr  # lo que impriman las librerias va a la consola, no al canal de respuestas


def send(o):
    OUT.write(json.dumps(o, ensure_ascii=False) + '\n')
    OUT.flush()


class UserErr(Exception):
    pass


import numpy as np

TTS = None
ASR = None
REFS = {}
SR_IN, SR_OUT = 16000, 24000


def load(jid):
    global TTS, ASR
    if TTS is None:
        send({'id': jid, 'estado': 'Cargando NeuTTS Nano Spanish (la primera vez se descarga, puede tardar unos minutos)…'})
        from neutts import NeuTTS
        TTS = NeuTTS(backbone_repo='neuphonic/neutts-nano-spanish', backbone_device='cpu',
                     codec_repo='neuphonic/neucodec', codec_device='cpu')
    if ASR is None:
        send({'id': jid, 'estado': 'Cargando el reconocedor de voz (solo la primera vez)…'})
        from transformers import pipeline
        ASR = pipeline('automatic-speech-recognition', model='openai/whisper-small', device='cpu')


def read_audio(raw):
    import soundfile as sf
    data, sr = sf.read(io.BytesIO(raw), dtype='float32', always_2d=True)
    w = data.mean(axis=1)
    if sr != SR_IN:
        import librosa
        w = librosa.resample(w, orig_sr=sr, target_sr=SR_IN)
    return np.ascontiguousarray(w, dtype=np.float32)


def trim(w, sr):
    """quita el silencio del principio y del final y se queda con 15 s como mucho"""
    if not len(w):
        return w
    fr = int(sr * .02)
    n = len(w) // fr
    if n < 3:
        return w
    e = np.sqrt((w[:n * fr].reshape(n, fr) ** 2).mean(axis=1))
    th = max(e.max() * .05, 1e-3)
    on = np.where(e > th)[0]
    if not len(on):
        return w
    a = max(0, on[0] * fr - int(sr * .15))
    b = min(len(w), (on[-1] + 1) * fr + int(sr * .2))
    return w[a:b][:sr * 15]


def chunks(text, maxc=220):
    text = re.sub(r'\s+', ' ', text).strip()
    out, cur = [], ''
    for s in re.split(r'(?<=[.!?…;:])\s+', text):
        while len(s) > maxc:  # frase demasiado larga: se corta por una coma o un espacio
            cut = max(s.rfind(', ', 0, maxc), s.rfind(' ', 0, maxc))
            cut = cut if cut > maxc // 3 else maxc
            part, s = s[:cut + 1].strip(), s[cut + 1:].strip()
            if cur:
                out.append(cur)
                cur = ''
            out.append(part)
        if cur and len(cur) + 1 + len(s) > maxc:
            out.append(cur)
            cur = s
        else:
            cur = (cur + ' ' + s).strip()
    if cur:
        out.append(cur)
    return [c for c in out if re.search(r'\w', c)]


def to_wav(y, sr):
    import soundfile as sf
    b = io.BytesIO()
    sf.write(b, y, sr, format='WAV', subtype='PCM_16')
    return b.getvalue()


def job(m):
    jid = m.get('id')
    text = str(m.get('text') or '').strip()
    if not text:
        raise UserErr('Escribe el texto que quieres oír.')
    if len(text) > 3000:
        raise UserErr('El texto es demasiado largo (máximo 3000 letras).')
    load(jid)
    raw = base64.b64decode(m.get('audio') or '')
    key = hashlib.sha1(raw).hexdigest()
    if key not in REFS:
        try:
            w = trim(read_audio(raw), SR_IN)
        except Exception:
            raise UserErr('No se pudo leer el audio con tu voz.')
        if len(w) < SR_IN * 2.5:
            raise UserErr('El audio con tu voz es muy corto: hacen falta al menos 3 segundos hablando.')
        send({'id': jid, 'estado': 'Escuchando tu voz…'})
        ref_text = ASR({'raw': w, 'sampling_rate': SR_IN},
                       generate_kwargs={'language': 'spanish', 'task': 'transcribe'})['text'].strip()
        if len(re.sub(r'\W', '', ref_text)) < 3:
            raise UserErr('No se entiende lo que dices en el audio. Prueba con otro en el que se te oiga claro.')
        fd, tmp = tempfile.mkstemp(suffix='.wav')
        os.close(fd)
        try:
            import soundfile as sf
            sf.write(tmp, w, SR_IN)
            codes = TTS.encode_reference(tmp)
        finally:
            try:
                os.remove(tmp)
            except OSError:
                pass
        if len(REFS) >= 4:
            REFS.pop(next(iter(REFS)))
        REFS[key] = (codes, ref_text)
    codes, ref_text = REFS[key]
    parts = chunks(text)
    if not parts:
        raise UserErr('El texto no tiene nada que leer.')
    out = []
    gap = np.zeros(int(SR_OUT * .28), dtype=np.float32)
    for i, p in enumerate(parts):
        send({'id': jid, 'estado': f'Creando el audio ({i + 1} de {len(parts)})…' if len(parts) > 1 else 'Creando el audio…'})
        y = np.asarray(TTS.infer(p, codes, ref_text), dtype=np.float32).reshape(-1)
        if out:
            out.append(gap)
        out.append(y)
    y = np.concatenate(out)
    pk = float(np.abs(y).max()) if len(y) else 0
    if pk > .99:
        y = y * (.99 / pk)
    send({'id': jid, 'wav': base64.b64encode(to_wav(y, SR_OUT)).decode('ascii'), 'ref_text': ref_text})


def main():
    send({'listo': True})
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            m = json.loads(line)
        except Exception:
            continue
        jid = m.get('id')
        try:
            job(m)
        except UserErr as e:
            send({'id': jid, 'error': str(e)})
        except Exception as e:
            traceback.print_exc()
            msg = f'{type(e).__name__}: {e}'
            gated = re.search(r'gated|401|403|unauthori[sz]ed|restricted|access to model|awaiting', msg, re.I)
            send({'id': jid, 'error': msg[:600], 'code': 'hf_token' if gated else ''})


if __name__ == '__main__':
    main()
`;
const isLocal = req => !req.headers['x-forwarded-for'] && !req.headers['x-forwarded-proto'] && !req.headers['ngrok-trace-id'] && /^(::1|127\.|::ffff:127\.)/.test(req.socket.remoteAddress || '');
function json(res, code, obj) { if (res.headersSent) return; res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(obj)); }
async function scritoApi(req, res, u) {
  try {
    if (u.pathname === '/scrito/search') { const q = u.searchParams.get('q') || ''; if (!q.trim()) return json(res, 400, { error: { message: 'Falta la búsqueda' } }); return json(res, 200, { results: await search(q, Math.min(10, +u.searchParams.get('n') || 6)) }); }
    if (u.pathname === '/scrito/voz' && req.method === 'POST') return vozApi(req, res);
    if (u.pathname === '/scrito/fetch') return json(res, 200, await readPage(u.searchParams.get('url') || ''));
    if (u.pathname === '/scrito/mcp' && req.method === 'GET') return json(res, 200, { ...mcpInfo(), local: isLocal(req) });
    if (u.pathname === '/scrito/mcp/call' && req.method === 'POST') {
      const b = JSON.parse((await readBody(req)).toString() || '{}'), e = mcp.get(b.server);
      if (!e || e.status !== 'listo') return json(res, 400, { error: { message: 'El servidor MCP «' + b.server + '» no está listo' } });
      const r = await e.client.request('tools/call', { name: b.tool, arguments: b.arguments || {} });
      return json(res, 200, r || {});
    }
    if (u.pathname === '/scrito/mcp/servers' && req.method === 'PUT') {
      // cambiar que programas se arrancan solo se permite desde este PC, nunca desde internet
      if (!isLocal(req)) return json(res, 403, { error: { message: 'Por seguridad, los servidores MCP solo se pueden añadir o cambiar desde el propio PC.' } });
      const b = JSON.parse((await readBody(req)).toString() || '{}'); if (!Array.isArray(b.servers)) return json(res, 400, { error: { message: 'Formato incorrecto' } });
      mcpSave({ servers: b.servers.filter(s => s && s.name) }); await mcpStartAll(); return json(res, 200, { ...mcpInfo(), local: true });
    }
    if (u.pathname === '/scrito/mcp/reload' && req.method === 'POST') { await mcpStartAll(); return json(res, 200, { ...mcpInfo(), local: isLocal(req) }); }
    return json(res, 404, { error: { message: 'No existe' } });
  } catch (err) { return json(res, 500, { error: { message: String(err.message || err).slice(0, 500) } }); }
}

/* ---------- cola de turnos ---------- */
const queue = []; let running = 0;
let lastAct = Date.now(); // última vez que alguien la usó (la vigilancia del .bat reinicia tras 20 min sin uso)
function positions() { queue.forEach((j, i) => j.tell(i + 1)); }
function next() {
  while (running < PARALLEL && queue.length) { const j = queue.shift(); running++; positions(); j.go(() => { running--; lastAct = Date.now(); next(); }); }
}

const server = http.createServer(async (req, res) => {
  cors(res);
  if (req.method === 'OPTIONS') { res.writeHead(204); return res.end(); }
  if (req.url === '/scrito/ping') { res.writeHead(200, { 'Content-Type': 'application/json' }); return res.end(JSON.stringify({ ok: true, cola: queue.length, trabajando: running, idle: (running || queue.length || VOZ.busy) ? 0 : Math.floor((Date.now() - lastAct) / 1000) })); }
  const ip = ipOf(req), until = blocked(ip);
  if (lockdown > Date.now() && !trusted.has(ip)) return send(res, 429, 'Ahora mismo no se aceptan conexiones nuevas. Prueba más tarde.');
  if (until) { res.setHeader('Retry-After', Math.ceil((until - Date.now()) / 1000)); return send(res, 429, 'Demasiados intentos con una clave incorrecta. Espera media hora.'); }
  if (!keyOk(req)) { fail(ip); return setTimeout(() => send(res, 401, 'Clave incorrecta'), 800); } // la espera frena a quien prueba claves
  fails.delete(ip); trusted.set(ip, Date.now()); lastAct = Date.now();
  const u0 = new URL(req.url, 'http://x'); if (u0.pathname.startsWith('/scrito/')) return scritoApi(req, res, u0);
  const hdr = { 'content-type': req.headers['content-type'] || 'application/json', accept: req.headers['accept'] || '*/*' };
  // solo se deja pasar lo que usan Scrito y el chat: nadie con la clave puede borrar o descargar modelos
  const ALLOW = req.method === 'POST' ? /^\/(v1\/chat\/completions|v1\/completions|chat\/completions|completion|api\/chat|api\/generate|api\/show)$/ : /^\/(v1\/models|models|api\/tags|api\/version|api\/ps|props|health)$/;
  if (!(req.method === 'GET' || req.method === 'POST') || !ALLOW.test(u0.pathname)) return send(res, 403, 'Eso no está permitido desde fuera.');

  if (req.method !== 'POST') { // listar modelos y similares: no pasan por la cola
    const u = upstream(req.method, req.url, null, hdr);
    u.on('response', r => { res.writeHead(r.statusCode, { 'Content-Type': r.headers['content-type'] || 'application/json' }); r.pipe(res); });
    u.on('error', () => send(res, 502, 'Tu IA no responde. Mira si el servidor sigue abierto.'));
    return u.end();
  }

  let body; try { body = await readBody(req); } catch (e) { return send(res, 413, 'La tarea es demasiado grande.'); }
  if (queue.length >= MAX_QUEUE) return send(res, 503, 'La cola está llena. Prueba en unos minutos.');

  // Se responde ya y, mientras espera, se le va diciendo su puesto en la cola
  res.writeHead(200, { 'Content-Type': 'application/x-ndjson', 'Cache-Control': 'no-cache', 'X-Accel-Buffering': 'no' });
  let gone = false, last = -1, up = null;
  const job = {
    tell(pos) { if (!gone && pos !== last) { last = pos; res.write(JSON.stringify({ scrito_queue: pos }) + '\n'); } },
    go(done) {
      if (gone) return done();
      log(`Turno de ${ip} (${req.url}). Esperando: ${queue.length}`);
      res.write(JSON.stringify({ scrito_queue: 0 }) + '\n');
      let fin = false; const end = () => { if (!fin) { fin = true; clearTimeout(tm); done(); } };
      const tm = setTimeout(() => { if (up) up.destroy(); if (!gone) { res.write(JSON.stringify({ error: { message: 'La tarea tardaba demasiado y se ha cortado.' } }) + '\n'); res.end(); } end(); }, JOB_TIMEOUT);
      up = upstream('POST', req.url, body, hdr);
      up.on('response', r => {
        if (r.statusCode >= 400) { let s = ''; r.on('data', c => s += c); r.on('end', () => {
          let m = s; try { const j = JSON.parse(s); m = (j.error && (j.error.message || j.error)) || s; } catch (e) {}
          if (!gone) { res.write(JSON.stringify({ error: { message: String(m).slice(0, 500), status: r.statusCode } }) + '\n'); res.end(); } end(); }); return; }
        r.on('data', c => { if (!gone) res.write(c); });
        r.on('end', () => { if (!gone) res.end(); end(); });
        r.on('error', () => { if (!gone) res.end(); end(); });
      });
      up.on('error', () => { if (!gone) { res.write(JSON.stringify({ error: { message: 'Tu IA no responde. Mira si el servidor sigue abierto.' } }) + '\n'); res.end(); } end(); });
      up.end(body);
    }
  };
  // si quien espera cierra la pagina, deja su sitio en la cola (o se corta su tarea)
  res.on('close', () => { if (res.writableEnded) return; gone = true; const i = queue.indexOf(job); if (i >= 0) { queue.splice(i, 1); positions(); } if (up) up.destroy(); });
  queue.push(job); log(`Nueva tarea de ${ip}. En cola: ${queue.length}, trabajando: ${running}`);
  job.tell(queue.length); next();
});
server.requestTimeout = 0; server.headersTimeout = 60e3;
server.listen(PORT, '127.0.0.1', () => { log(`Puerta de Scrito lista en el puerto ${PORT} -> ${TARGET.origin}. Una tarea cada vez, las demas esperan su turno.`); mcpStartAll(); });
process.on('exit', () => { for (const [, e] of mcp) if (e.client) e.client.close(); if (VOZ.proc) VOZ.proc.kill(); });
