; Inno Setup script. Build: iscc /DAppVersion=1.0.0 installer\ingun.iss
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
[Setup]
AppId={{2F0B6C1E-8D3A-4B57-9E43-7C51D0A9E6B2}
AppName=IngUn Compress
AppVersion={#AppVersion}
UninstallDisplayName=IngUn Compress
AppPublisher=IngUn
DefaultDirName={autopf}\IngUn Compress
DisableProgramGroupPage=yes
; Installs for the current user without administrator rights by default.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir=..\dist
OutputBaseFilename=IngUn-Compress-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\IngUnCompress.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
ChangesAssociations=yes

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\IngUn Compress"; Filename: "{app}\IngUnCompress.exe"
Name: "{autodesktop}\IngUn Compress"; Filename: "{app}\IngUnCompress.exe"; Tasks: desktopicon

[Registry]
; Double-clicking the app's own two kinds of files. Others only list it under "Open with".
Root: HKA; Subkey: "Software\Classes\.ingun"; ValueType: string; ValueData: "IngUnCompress.File"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.ingunpub"; ValueType: string; ValueData: "IngUnCompress.File"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\IngUnCompress.File"; ValueType: string; ValueData: "IngUn Compress"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\IngUnCompress.File\DefaultIcon"; ValueType: string; ValueData: "{app}\IngUnCompress.exe,0"
Root: HKA; Subkey: "Software\Classes\IngUnCompress.File\shell\open\command"; ValueType: string; ValueData: """{app}\IngUnCompress.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.zip\OpenWithProgids"; ValueType: string; ValueName: "IngUnCompress.File"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.7z\OpenWithProgids"; ValueType: string; ValueName: "IngUnCompress.File"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.rar\OpenWithProgids"; ValueType: string; ValueName: "IngUnCompress.File"; ValueData: ""; Flags: uninsdeletevalue

[Run]
Filename: "{app}\IngUnCompress.exe"; Description: "{cm:LaunchProgram,IngUn Compress}"; Flags: nowait postinstall skipifsilent
