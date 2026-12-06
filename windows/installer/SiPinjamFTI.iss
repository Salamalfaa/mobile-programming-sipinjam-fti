#define AppName "SiPinjamFTI"
#define AppVersion "1.0.5"
#define ReleaseDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{E9B811E5-4A6A-47F9-A8E5-919C659A2370}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=SiPinjamFTI
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
UninstallDisplayIcon={app}\inventoryfti.exe
SetupIconFile=..\runner\resources\app_icon.ico
OutputDir=..\..\build\installer
OutputBaseFilename=SiPinjamFTI-Windows-Setup-{#AppVersion}
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
Compression=lzma
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "{#ReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\..\build\installer\vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\inventoryfti.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\inventoryfti.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "Buat shortcut di Desktop"; GroupDescription: "Shortcut:"; Flags: unchecked

[Run]
Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Memasang Microsoft Visual C++ Runtime..."; Flags: runhidden waituntilterminated
Filename: "{app}\inventoryfti.exe"; Description: "Jalankan {#AppName}"; Flags: postinstall nowait skipifsilent
