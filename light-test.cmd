@echo off
rem Cash Grab lighting test. Works in its own folder; the normal game folder is only read.
title Cash Grab lighting test
set GODOT=C:\Godot\Godot_v4.7.1-stable_win64_console.exe
set TEST=C:\Users\Jampa\cashgrab-lighttest
set GAME=C:\Users\Jampa\cashgrab-auto
if not exist "%GODOT%" (
  echo Godot was not found at %GODOT%
  echo Take a picture of this window and send it to Claude.
  pause
  exit /b 1
)
if exist "%TEST%\godot\project.godot" goto update
echo Step 1 of 3: downloading the test copy. This can take a while...
rem Takes what it can from the files already on this PC, and downloads the rest (300 MB at most).
git clone --no-checkout --filter=blob:none --reference-if-able "%GAME%" --single-branch -b lighting-test https://github.com/Asj-cmd/SAP_Game.git "%TEST%"
if errorlevel 1 goto failed
cd /d "%TEST%"
git sparse-checkout set godot
git checkout lighting-test
if errorlevel 1 goto failed
if exist "%GAME%\godot\.godot" (
  echo Copying the prepared files so the next step is shorter...
  robocopy "%GAME%\godot\.godot" "%TEST%\godot\.godot" /E /NFL /NDL /NJH /NJS /NP >nul
)
goto prepare
:update
echo Step 1 of 3: the test copy is already here, checking for a newer one...
cd /d "%TEST%"
git fetch origin lighting-test
if errorlevel 1 goto prepare
git reset --hard FETCH_HEAD
:prepare
cd /d "%TEST%"
echo Step 2 of 3: preparing the pictures. The first time can take several minutes...
"%GODOT%" --headless --path godot --import >light-test-prepare.log 2>&1
echo Step 3 of 3: starting the game...
"%GODOT%" --path godot
echo.
echo The game has closed. If it never opened, take a picture of this window and send it to Claude.
pause
exit /b 0
:failed
echo.
echo The download did not work. Take a picture of this window and send it to Claude.
pause
exit /b 1
