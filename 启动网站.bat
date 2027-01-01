@echo off
setlocal EnableExtensions
cd /d "%~dp0"
set "ROOT=%~dp0"
set "NODE=%ROOT%.runtime\node\node.exe"
set "PATH=%ROOT%.runtime\node;%PATH%"
set "WRANGLER_SEND_METRICS=false"
set "CI=1"
set "PORT=8788"
set "URL=http://127.0.0.1:%PORT%/"

rem ---- Already running? Just open the browser ----
powershell -NoProfile -Command "try{$c=New-Object Net.Sockets.TcpClient;$c.Connect('127.0.0.1',8788);$c.Close();exit 0}catch{exit 1}"
if not errorlevel 1 (
  echo Jasna-LTX is already running: %URL%
  start "" "%URL%"
  exit /b 0
)

if not exist "%NODE%" (
  echo [ERROR] Portable Node not found: %NODE%
  pause
  exit /b 1
)
if not exist "%ROOT%node_modules\wrangler\bin\wrangler.js" (
  echo [ERROR] wrangler not installed. See README-LOCAL.md.
  pause
  exit /b 1
)

echo Starting Jasna-LTX local server on %URL% ...
start "Jasna-LTX Local Server - close this window to stop" /min "%NODE%" "%ROOT%node_modules\wrangler\bin\wrangler.js" pages dev . --port %PORT% --ip 127.0.0.1 --kv LTX_KV

rem ---- Wait until the port is ready (max 30s) ----
powershell -NoProfile -Command "for($i=0;$i -lt 60;$i++){try{$c=New-Object Net.Sockets.TcpClient;$c.Connect('127.0.0.1',8788);$c.Close();exit 0}catch{Start-Sleep -Milliseconds 500}}; exit 1"
if errorlevel 1 (
  echo [ERROR] Server did not become ready in 30s.
  echo Open the minimized "Jasna-LTX Local Server" window to see the logs.
  pause
  exit /b 1
)

start "" "%URL%"
exit /b 0
