@echo off
setlocal
set "ROOT=%~dp0"
set "GODOT=%ROOT%..\tools\godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
  echo Godot 4.8 console binary was not found at:
  echo %GODOT%
  echo Open project.godot with Godot 4.8 or newer instead.
  pause
  exit /b 1
)
rem Keep this console attached so parse errors and startup failures stay visible.
"%GODOT%" --path "%ROOT%." --resolution 1280x720
set "CODE=%ERRORLEVEL%"
if not "%CODE%"=="0" (
  echo.
  echo Last Encore exited with error code %CODE%.
  pause
)
exit /b %CODE%
