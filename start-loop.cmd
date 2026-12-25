@echo off
rem Starts the CashGrab autobuild loop in its own window. Does nothing if a loop is already running.
rem suburban-map copy: runs in the folder this file sits in (C:\Users\Jampa\cashgrab-suburban), not cashgrab-auto.
rem It has no scheduled watchdog; that stays with cashgrab-auto.
set GODOT_BIN=C:\Godot\Godot_v4.7.1-stable_win64_console.exe
set PLANNER_MODEL=opus
set WORKER_MODEL=opus
set MAX_TURNS=120
cd /d "%~dp0"
rem Run by hand (no argument): forget earlier watchdog crashes. The watchdog passes "watchdog".
if not "%1"=="watchdog" node autobuild\watchdog.mjs --reset
node autobuild\lock.mjs --check
if %ERRORLEVEL%==0 (
  echo Loop already running
  exit /b 0
)
start "CashGrab suburban loop" cmd /k node autobuild/loop.mjs
