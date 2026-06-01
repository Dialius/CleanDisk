@echo off
:: ============================================================
::  VinTheGreat CleanDisk v1.0
::  Double-click launcher -- auto elevate to Administrator
:: ============================================================

:: Check if already running as Admin
net session >nul 2>&1
if %errorLevel% == 0 (
    goto :RUN
) else (
    goto :ELEVATE
)

:ELEVATE
:: Re-launch this script as Administrator
powershell -WindowStyle Hidden -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
exit /b

:RUN
:: Set window title and size
title VinTheGreat CleanDisk v1.0
mode con: cols=70 lines=50

:: Run the PowerShell cleanup script
powershell -ExecutionPolicy Bypass -File "%~dp0CleanDisk.ps1" -Force

:: Keep window open after done
echo.
echo   Press any key to close...
pause >nul
exit
