@echo off
setlocal
set "ROOT=%~dp0"
set "GODOT=%ROOT%..\tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot 4.8 was not found at:
  echo %GODOT%
  echo Open project.godot with Godot 4.8 or newer instead.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%ROOT%." --resolution 1280x720
