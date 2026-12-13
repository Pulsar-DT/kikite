; Inno Setup script for Kikite Windows installer
; Invoke from repository root:
;   iscc /DMyAppVersion=1.0.0 windows\installer\kikite.iss

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

[Setup]
AppId={{B7F4E2A9-5C1D-4E8B-9A3F-2D6C8E1A4B70}
AppName=Kikite
AppVersion={#MyAppVersion}
AppVerName=Kikite {#MyAppVersion}
AppPublisher=Kikite
DefaultDirName={autopf}\Kikite
DefaultGroupName=Kikite
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\dist
OutputBaseFilename=kikite-v{#MyAppVersion}-windows-x64-setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\kikite.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Kikite"; Filename: "{app}\kikite.exe"
Name: "{autodesktop}\Kikite"; Filename: "{app}\kikite.exe"; Tasks: desktopicon

[Registry]
Root: HKA; Subkey: "Software\Classes\kikite"; ValueType: string; ValueName: ""; ValueData: "URL:Kikite Protocol"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\kikite"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\kikite\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\kikite.exe,0"
Root: HKA; Subkey: "Software\Classes\kikite\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\kikite.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\onzoku"; ValueType: string; ValueName: ""; ValueData: "URL:Onzoku Protocol"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\onzoku"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\onzoku\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\kikite.exe,0"
Root: HKA; Subkey: "Software\Classes\onzoku\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\kikite.exe"" ""%1"""

[Run]
Filename: "{app}\kikite.exe"; Description: "{cm:LaunchProgram,Kikite}"; Flags: nowait postinstall skipifsilent
