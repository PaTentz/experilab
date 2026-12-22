@echo off
rem Starts EXPERILAB without the editor. Godot 4.8 is looked for in this order:
rem the GODOT variable (set GODOT=C:\path\to\Godot.exe), the owner's own copy, "godot" from your PATH.
set "EXE=C:\Users\Razonard\Downloads\Godot_v4.8-stable_win64.exe"
if not exist "%EXE%" set "EXE=godot"
if defined GODOT set "EXE=%GODOT%"
if not "%EXE%"=="godot" goto start
where godot >nul 2>nul && goto start
echo Godot 4.8 not found. Say where it is:  set GODOT=C:\path\to\Godot.exe  and start this again.
pause
exit /b 1
:start
start "" "%EXE%" --path "%~dp0."
