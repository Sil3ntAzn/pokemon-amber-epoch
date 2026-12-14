# Builds an installable release of Kindlewild.
#
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1 -Version 2.0.0
#
# 1. sets the game's version in project.godot
# 2. runs the headless battle/shop test (tests/sim_test.gd)
# 3. exports build\Kindlewild.exe (all game data embedded)
# 4. builds dist\Kindlewild-Setup-<version>.exe with Inno Setup
# Nothing is uploaded anywhere: publishing to GitHub is a separate, manual step.
param(
  [Parameter(Mandatory = $true)] [string]$Version,
  [switch]$SkipTests
)
$ErrorActionPreference = "Continue"   # native tools write progress to stderr
if ($Version -notmatch '^\d+\.\d+\.\d+$') { Write-Error "Version must look like 2.0.0"; exit 1 }

$root = Split-Path $PSScriptRoot -Parent
$game = Join-Path $root "game"
$build = Join-Path $root "build"
$godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $godot)) { $godot = (Get-Command Godot_v4.7.2-stable_win64_console.exe -ErrorAction SilentlyContinue).Source }
$templates = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
if (-not (Test-Path (Join-Path $templates "windows_release_x86_64.exe"))) {
  Write-Error "Godot 4.7.2 export templates are missing. Godot editor > Editor > Manage Export Templates > Download and Install."; exit 1
}
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { Write-Error "Inno Setup 6 is missing: winget install JRSoftware.InnoSetup"; exit 1 }

# 1. version
$proj = Join-Path $game "project.godot"
$text = [System.IO.File]::ReadAllText($proj)
$text = [regex]::Replace($text, 'config/version="[^"]*"', "config/version=`"$Version`"")
[System.IO.File]::WriteAllText($proj, $text)
Write-Host "Version set to $Version"

# 2. tests
& $godot --headless --path $game --import 2>&1 | Out-Null
if (-not $SkipTests) {
  $out = & $godot --headless --path $game -s res://tests/sim_test.gd 2>&1 | Out-String
  if ($out -notmatch "SIM TEST OK") { Write-Host $out; Write-Error "Battle test failed."; exit 1 }
  Write-Host "Battle test passed"
}

# 3. export
if (Test-Path $build) { Remove-Item $build -Recurse -Force }
New-Item -ItemType Directory -Force $build | Out-Null
$exe = Join-Path $build "Kindlewild.exe"
& $godot --headless --path $game --export-release "Windows Desktop" $exe 2>&1 | Select-String "ERROR" | ForEach-Object { Write-Host $_ }
if (-not (Test-Path $exe)) { Write-Error "Export failed - no .exe was produced."; exit 1 }
Write-Host ("Exported build\Kindlewild.exe ({0:N0} MB)" -f ((Get-Item $exe).Length / 1MB))

# 4. installer
& $iscc "/DAppVersion=$Version" (Join-Path $root "installer\CritterClash.iss") | Select-String "Successful|Error" | ForEach-Object { Write-Host $_ }
$setup = Join-Path $root "dist\Kindlewild-Setup-$Version.exe"
if (-not (Test-Path $setup)) { Write-Error "Inno Setup did not produce $setup"; exit 1 }
Write-Host "Release ready: $setup"
