@echo off
setlocal
for %%F in ("%~dp0..") do set "repo=%%~fF"
set "project=%repo%\godot"
set "engine=%VOZ_GODOT_EXE%"
if not defined engine set "engine=%repo%\..\Godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%engine%" (
    echo Godot executable not found.
    exit /b 1
)
for /f "delims=" %%H in ('git -c "safe.directory=%repo%" -C "%repo%" rev-parse --short HEAD') do set "revision=%%H"
if not defined revision (
    echo Could not identify the game checkout.
    exit /b 1
)
git -c "safe.directory=%repo%" -c core.safecrlf=false -C "%repo%" diff --quiet --ignore-space-at-eol HEAD -- godot supabase
if errorlevel 1 set "dirty=+local"
for /f "delims=" %%U in ('git -c "safe.directory=%repo%" -C "%repo%" ls-files --others --exclude-standard -- godot supabase') do set "dirty=+local"
if /i "%~1"=="--check" (
    echo Windows checkout: %revision%%dirty%
    exit /b 0
)
if not exist "%project%\.godot\global_script_class_cache.cfg" (
    start "" /wait /min /d "%project%" "%engine%" --headless --editor --import --path "%project%"
    if errorlevel 1 exit /b 1
)
start "" /d "%project%" "%engine%" --path "%project%" --resolution 430x932 -- --desktop-checkpoint=%revision%%dirty%
exit /b 0
