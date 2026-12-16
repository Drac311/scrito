@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title IA para Scrito
cd /d "%~dp0"
rem Los ajustes (y la clave) se guardan en tu usuario, asi no cambian aunque muevas o vuelvas a descargar este archivo
set "CFGDIR=%APPDATA%\Scrito"
if not exist "%CFGDIR%" mkdir "%CFGDIR%" >nul 2>&1
set "CFG=%CFGDIR%\scrito-ia.cfg"
if not exist "%CFG%" if exist "%~dp0scrito-ia.cfg" copy /y "%~dp0scrito-ia.cfg" "%CFG%" >nul

echo.
echo  ==============================================
echo     IA local para Scrito  (con ngrok)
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
  pause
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
  pause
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
  pause
  exit /b 0
)
if not defined SEL goto lista
for /f "delims=0123456789" %%x in ("!SEL!") do goto lista
if !SEL! lss 1 goto lista
if !SEL! gtr !n! goto lista
set "KIND=!k%SEL%!"
set "MODEL=!m%SEL%!"
if "!KIND!"=="ollama" goto usarOllama
goto usarGguf

rem =====================================================================
:usarOllama
echo.
echo  Cargando !MODEL! en Ollama ^(puede tardar un poco la primera vez^)...
curl -s http://localhost:11434/api/generate -d "{\"model\":\"!MODEL!\",\"keep_alive\":\"60m\"}" >nul 2>&1
set "TARGET=http://localhost:11434"
set "SERVER=Ollama"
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
  pause
  exit /b 1
)
call :guardarCfg
for %%f in ("!MODEL!") do (set "SHOWNAME=%%~nf" & set "MDIR=%%~dpf")

rem --- proyector de vision (mmproj): en la carpeta del modelo o en las de encima ---
set "MMPROJ="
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
  set /p "SELP=  Elige uno (Intro = el 1): "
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
  set /p "REPO=  Repositorio: "
  if defined REPO call :bajarMmproj "!REPO!"
)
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
start "llama-server (no cierres esta ventana)" /min "!LS!" -m "!MODEL!" !VISION! --host 127.0.0.1 --port 8080 -c 8192 -ngl 99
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
set "SERVER=llama-server"
goto tunel

rem =====================================================================
:tunel
echo.
echo  Abriendo el tunel de ngrok...
set "POL=%TEMP%\scrito-ngrok-policy.yml"
call :escribirPolitica
taskkill /f /im ngrok.exe >nul 2>&1
set "HOSTH=!TARGET:http://=!"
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
if not defined URL (
  echo  ngrok no arranca. Mira su ventana para ver el error.
  pause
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
if defined PROTEGIDO (start "" "https://drac311.github.io/scrito/?ai=!URL!&k=!SCRITO_KEY!#foto") else (start "" "https://drac311.github.io/scrito/?ai=!URL!#foto")
echo  Deja esta ventana abierta mientras uses Scrito.
echo  Cuando acabes, pulsa una tecla aqui para apagarlo todo.
pause >nul
taskkill /f /im ngrok.exe >nul 2>&1
taskkill /f /im llama-server.exe >nul 2>&1
echo  Apagado.
timeout /t 2 /nobreak >nul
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
>> "%POL%" echo             access-control-allow-methods: "GET, POST, OPTIONS"
>> "%POL%" echo             access-control-allow-headers: "authorization, content-type, ngrok-skip-browser-warning"
>> "%POL%" echo             access-control-max-age: "86400"
>> "%POL%" echo   - expressions: ["!('authorization' in req.headers) || req.headers['authorization'][0] != 'Bearer %SCRITO_KEY%'"]
>> "%POL%" echo     actions:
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
for /f "tokens=1,* delims==" %%a in ('powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(Get-Content -LiteralPath $env:BATF -Raw) -split ('#PS'+'-START#'); iex $s[1]"') do if "%%a"=="MMPROJ" set "MMPROJ=%%b"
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
