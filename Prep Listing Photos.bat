@echo off
rem Listing Photo Prep - two ways to use this:
rem   1. Drag a folder of photos (or some photos) onto this file's icon.
rem   2. Double-click this file, drag a folder into the window and press Enter.
rem Your original photos are never changed. Results go in a "Ready to List" folder.
setlocal DisableDelayedExpansion
title Listing Photo Prep
set "SCRIPT=%~dp0Prep-ListingPhotos.ps1"
if exist "%SCRIPT%" goto start
echo.
echo Can't find Prep-ListingPhotos.ps1 next to this file.
echo Unzip the whole download first (right-click the zip ^> Extract All), then use the
echo "Prep Listing Photos.bat" inside the unzipped folder.
echo.
pause
exit /b

:start
if not "%~1"=="" goto dropped

echo ============================================================
echo  Listing Photo Prep
echo  Square, bright, privacy-safe listing photos. Originals are never changed.
echo ============================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -ShowSettings

:ask
echo.
echo Drag a folder of photos (or some photos) into this window, then press Enter.
echo Type S and Enter to change settings. Press Enter on an empty line to close.
set "P="
set /p "P=> "
if not defined P exit /b
setlocal EnableDelayedExpansion
set "Q=!P:"=!"
if /i "!Q!"=="S" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -Setup
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" !P!
)
endlocal
goto ask

:dropped
powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %*
echo.
pause
exit /b
