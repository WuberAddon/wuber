@echo off
title Wuber Streamer Kit
rem Double-click me. I set up OBS for streaming WoW Forever with Wuber, then open the START HERE page.
if not exist "%~dp0setup\wuber-kit.ps1" (
  echo.
  echo   The kit is still inside its zip file.
  echo   Close this window, right-click the zip, choose "Extract All",
  echo   then open the new folder and double-click START HERE there.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup\wuber-kit.ps1"
if errorlevel 1 (
  echo.
  pause
)
