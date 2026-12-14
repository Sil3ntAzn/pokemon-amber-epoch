@echo off
rem Bring maps you saved in Tiled back into the game
"F:\ZombieGame\tools\ComfyUI_windows_portable\python_embeded\python.exe" -I "%~dp0tiled.py" import %*
