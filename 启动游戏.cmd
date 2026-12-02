@echo off
setlocal
set "engine=%~dp0runtime\godot.exe"
if exist "%engine%" goto run
where godot >nul 2>nul
if not errorlevel 1 (
  set "engine=godot"
  goto run
)
echo Install Godot 4.7.2 on PATH or copy it to runtime\godot.exe.
pause
exit /b 1
:run
if not exist "%~dp0.godot\imported" (
  "%engine%" --headless --path "%~dp0." --import
  if errorlevel 1 exit /b 1
)
start "" "%engine%" --path "%~dp0."
