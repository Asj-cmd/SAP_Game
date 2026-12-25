@echo off
rem Double-click to play the suburban-map copy of Cash Grab (the game in the folder this file sits in).
rem The game in cashgrab-auto is not touched.
cd /d "%~dp0"
set GAME_EXE=C:\Godot\Godot_v4.7.1-stable_win64.exe
if not exist "%GAME_EXE%" (
  echo Godot was not found at %GAME_EXE%
  pause
  exit /b 1
)
start "" "%GAME_EXE%" --path "%~dp0godot"
