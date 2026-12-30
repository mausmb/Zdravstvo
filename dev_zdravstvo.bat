@echo off
setlocal
cd /d "%~dp0"
title ROS Web Zdravstvo (ZIS Prototip :4100) + RosZisBridge (:17443)

set "NLS_LANG=SLOVENIAN_SLOVENIA.EE8MSWIN1250"
set "APP_PORT=4100"

echo ==============================================================
echo   ROS Web Zdravstvo (ZIS Prototip)
echo   Web streznik:   http://localhost:4100
echo   RosZisBridge:   http://127.0.0.1:17443
echo   Payten TCP Sim: 127.0.0.1:18250
echo   NLS_LANG:       %NLS_LANG%
echo ==============================================================

if exist "%~dp0RosZisBridge\bin\RosZisBridge.exe" (
    tasklist /FI "IMAGENAME eq RosZisBridge.exe" 2>nul | find /I "RosZisBridge.exe" >nul
    if errorlevel 1 (
        echo Zaganjam lokalni most RosZisBridge.exe ^(127.0.0.1:17443^)...
        start "" "%~dp0RosZisBridge\bin\RosZisBridge.exe" --minimized
    ) else (
        echo Lokalni most RosZisBridge.exe ze tece.
    )
) else (
    echo [OPOZORILO] RosZisBridge\bin\RosZisBridge.exe se ni preveden. Zaganjam build_bridge.bat...
    call "%~dp0RosZisBridge\build_bridge.bat"
    if exist "%~dp0RosZisBridge\bin\RosZisBridge.exe" (
        start "" "%~dp0RosZisBridge\bin\RosZisBridge.exe" --minimized
    )
)

node --watch --watch-path=src --watch-path=views src/server.js
endlocal
