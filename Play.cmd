@echo off
setlocal
if not defined HEATSLIDE_GODOT set "HEATSLIDE_GODOT=godot"
"%HEATSLIDE_GODOT%" --path "%~dp0."
if errorlevel 1 (
  echo Open project.godot in Godot 4.7.2 or set HEATSLIDE_GODOT to your Godot executable.
  pause
  exit /b 1
)
