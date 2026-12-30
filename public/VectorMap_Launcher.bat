@echo off
title VectorMap Launcher
set "VM_URL=https://ais-pre-k36vwg3v66gxjjjp6twybj-173502373095.asia-southeast1.run.app"
if exist "%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe" (
  start "" "%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe" --app="%VM_URL%"
  exit /b
)
if exist "%ProgramFiles%\Microsoft\Edge\Application\msedge.exe" (
  start "" "%ProgramFiles%\Microsoft\Edge\Application\msedge.exe" --app="%VM_URL%"
  exit /b
)
where msedge >nul 2>nul
if %errorlevel%==0 (
  start "" msedge --app="%VM_URL%"
  exit /b
)
if exist "%ProgramFiles%\Google\Chrome\Application\chrome.exe" (
  start "" "%ProgramFiles%\Google\Chrome\Application\chrome.exe" --app="%VM_URL%"
  exit /b
)
if exist "%LocalAppData%\Google\Chrome\Application\chrome.exe" (
  start "" "%LocalAppData%\Google\Chrome\Application\chrome.exe" --app="%VM_URL%"
  exit /b
)
where chrome >nul 2>nul
if %errorlevel%==0 (
  start "" chrome --app="%VM_URL%"
  exit /b
)
start "" "%VM_URL%"
exit /b
