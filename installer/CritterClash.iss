; Inno Setup 6 script for Kindlewild (Godot version).
; Build with tools\release.ps1 (it passes the version). By hand:
;   ISCC.exe /DAppVersion=2.0.0 installer\CritterClash.iss
;
; AppId is the same as the earlier HTML version's installer, so this one upgrades it in place.
; Kindlewild is free. Nothing in this installer asks for payment.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppName "Kindlewild"
#define AppExe "Kindlewild.exe"

[Setup]
AppId={{B3D6F7A2-5C1E-4B8E-9A47-C11C1A5E0001}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Kindlewild (free fan project)
AppComments=Free, non-commercial fan project. Not affiliated with or endorsed by Nintendo, Game Freak, Creatures Inc. or The Pokemon Company.
VersionInfoVersion={#AppVersion}
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UsePreviousAppDir=yes
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
SetupIconFile=..\game\icon.ico
WizardStyle=modern
InfoBeforeFile=..\installer\ABOUT.txt
OutputDir=..\dist
OutputBaseFilename=Kindlewild-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\build\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\CREDITS.txt"; DestDir: "{app}"; Flags: ignoreversion

[InstallDelete]
; The HTML version installed a single page; the Godot build replaces it.
Type: files; Name: "{app}\CritterClash.html"
Type: files; Name: "{app}\CritterClash.exe"
Type: filesandordirs; Name: "{app}\*.pck"

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Play {#AppName} now"; Flags: nowait postinstall skipifsilent
