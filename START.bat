@echo off
setlocal
REM SnapSpot Utilities Launcher
REM Detects Node.js or Python, starts a local server on port 8081 and opens the
REM utilities in a new browser window as soon as the server accepts connections.

set "UTILS_URL=http://localhost:8081"
set "UTILS_PORT=8081"

echo =====================================
echo  SnapSpot Utilities Launcher
echo =====================================
echo.

REM Check for Node.js
where /q npx
if %ERRORLEVEL% EQU 0 goto :RunNode

REM Check for Python
where /q python
if %ERRORLEVEL% EQU 0 goto :RunPython

goto :NoServer

:RunNode
echo [OK] Node.js detected - starting http-server...
echo.
echo Server starting on %UTILS_URL%
echo Browser opens automatically once the server is ready...
echo.
echo Press Ctrl+C to stop the server
echo.
call :OpenBrowserWhenReady
npx --yes http-server -p %UTILS_PORT% --cors
goto :End

:RunPython
echo [OK] Python detected - starting HTTP server...
echo.
echo Server starting on %UTILS_URL%
echo Browser opens automatically once the server is ready...
echo.
echo Press Ctrl+C to stop the server
echo.
call :OpenBrowserWhenReady
python -m http.server %UTILS_PORT%
goto :End

:NoServer
echo [ERROR] No HTTP server found!
echo.
echo SnapSpot Utilities requires either Node.js or Python to run.
echo Please install one of the following:
echo.
echo Node.js (Recommended):
echo   Download: https://nodejs.org/
echo   After installing, run this script again
echo.
echo Python:
echo   Download: https://www.python.org/downloads/
echo   After installing, run this script again
echo.
pause
goto :End

:End
exit /b


:OpenBrowserWhenReady
REM Waits in the background until the local server accepts connections, then
REM opens the utilities in a new window of the default browser. Falls back to
REM the normal handler (usually a new tab) when the browser cannot be resolved.
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" (
    timeout /t 5 /nobreak >nul
    start "" "%UTILS_URL%"
    exit /b 0
)
start "" /b powershell -NoProfile -ExecutionPolicy Bypass -Command "$u='%UTILS_URL%';$p=%UTILS_PORT%;$ok=$false;for($i=0;$i -lt 240;$i++){try{$c=New-Object Net.Sockets.TcpClient;$c.Connect('127.0.0.1',$p);$c.Close();$ok=$true;break}catch{Start-Sleep -Milliseconds 250}};if(-not $ok){Write-Host 'Server did not start within 60 seconds - open %UTILS_URL% manually.';exit 1};$id=$null;try{$id=(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice' -ErrorAction Stop).ProgId}catch{};$exe=$null;if($id){try{$cmd=(Get-ItemProperty ('Registry::HKEY_CLASSES_ROOT\'+$id+'\shell\open\command') -ErrorAction Stop).'(default)';$q=[char]34;if($cmd.StartsWith($q)){$end=$cmd.IndexOf($q,1);if($end -gt 1){$exe=$cmd.Substring(1,$end-1)}}else{$exe=($cmd -split '\s+')[0]}}catch{}};if($exe -and (Test-Path -LiteralPath $exe)){if($id -like 'Firefox*'){$a=@('-new-window',$u)}else{$a=@('--new-window',$u)};Start-Process -FilePath $exe -ArgumentList $a}else{Start-Process $u}"
exit /b 0
