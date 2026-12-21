@echo off
chcp 65001 >nul

net session >nul 2>&1
if %errorLevel% == 0 (
    goto :RUN
) else (
    goto :ELEVATE
)

:ELEVATE
powershell -WindowStyle Hidden -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
exit /b

:RUN
title VinTheGreat CleanDisk v2.0
mode con: cols=92 lines=44

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0CleanDisk.ps1" -Force %*

echo.
echo   Press any key to close...
pause >nul
exit
