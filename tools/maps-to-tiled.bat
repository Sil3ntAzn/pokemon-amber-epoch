@echo off
rem Open the maps in Tiled: maps_tiled\critterclash.tiled-project
"F:\ZombieGame\tools\ComfyUI_windows_portable\python_embeded\python.exe" -I "%~dp0tiled.py" export %*
