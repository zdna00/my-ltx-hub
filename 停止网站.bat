@echo off
setlocal EnableExtensions
set "ROOT=%~dp0"

rem ---- Stop every node/workerd process launched from this project folder ----
powershell -NoProfile -Command "$root = $env:ROOT; $t = @(Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and ($_.Name -eq 'node.exe' -or $_.Name -eq 'workerd.exe') }); if ($t.Count -eq 0) { exit 2 }; $t | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; exit 0"
if errorlevel 2 (
  echo Jasna-LTX is not running.
  exit /b 0
)

rem ---- Wait up to 5s for the port to be released ----
powershell -NoProfile -Command "for($i=0;$i -lt 10;$i++){ $c = Get-NetTCPConnection -LocalPort 8788 -State Listen -ErrorAction SilentlyContinue; if(-not $c){ exit 0 }; Start-Sleep -Milliseconds 500 }; exit 1"
if errorlevel 1 (
  echo Server port 8788 is still busy. Close the minimized server window manually.
  exit /b 1
)
echo Jasna-LTX stopped.
exit /b 0
