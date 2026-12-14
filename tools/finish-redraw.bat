@echo off
rem Run after the critter redraw finishes (tools\raw\redraw.log ends with REDRAW DONE):
rem imports the new sprites into Godot and checks every reference.
cd /d "%~dp0..\game"
"%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import
"F:\ZombieGame\tools\ComfyUI_windows_portable\python_embeded\python.exe" -I ..\tools\check-data.py
pause
