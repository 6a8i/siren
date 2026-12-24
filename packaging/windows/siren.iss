; Inno Setup script for Siren Media Server (Windows x64)
; Invoked by packaging/windows/build-windows.ps1 with:
;   ISCC /DMyAppVersion=<ver> /DMyAppNumericVersion=<x.y.z> /DStageDir=<dir> /DOutDir=<dir> /DIconPath=<ico> siren.iss

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0-dev"
#endif
#ifndef MyAppNumericVersion
  #define MyAppNumericVersion "0.0.0"
#endif
#ifndef StageDir
  #define StageDir "..\..\out\windows-stage"
#endif
#ifndef OutDir
  #define OutDir "..\..\out\packages"
#endif
#ifndef IconPath
  #define IconPath "..\..\Jellyfin.Server\Jellyfin.Server.ico"
#endif

[Setup]
AppId={{8A6E4D1F-3C2B-4B9E-9A51-7F6A81512E01}
AppName=Siren Server
AppVersion={#MyAppVersion}
AppVerName=Siren Server {#MyAppVersion}
AppPublisher=B-zn Digital
AppPublisherURL=https://github.com/6a8i/siren
AppSupportURL=https://github.com/6a8i/siren/issues
VersionInfoVersion={#MyAppNumericVersion}.0
DefaultDirName={autopf}\Siren
DefaultGroupName=Siren Server
AllowNoIcons=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=siren-server_{#MyAppVersion}_windows-x64-setup
SetupIconFile={#IconPath}
UninstallDisplayIcon={app}\Siren.exe
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
brazilianportuguese.AutoStartTask=Iniciar o Siren Server automaticamente com o Windows
english.AutoStartTask=Start Siren Server automatically with Windows
brazilianportuguese.LaunchAfterInstall=Iniciar o Siren Server agora
english.LaunchAfterInstall=Start Siren Server now
brazilianportuguese.OpenBrowserShortcut=Abrir Siren no Navegador
english.OpenBrowserShortcut=Open Siren in Browser
brazilianportuguese.ConsoleShortcut=Siren Server (Console)
english.ConsoleShortcut=Siren Server (Console)

[Tasks]
Name: "autostart"; Description: "{cm:AutoStartTask}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Siren Server"; Filename: "{sys}\wscript.exe"; Parameters: """{app}\start-background.vbs"""; WorkingDir: "{app}"; IconFilename: "{app}\Siren.exe"
Name: "{group}\{cm:ConsoleShortcut}"; Filename: "{app}\siren.bat"; WorkingDir: "{app}"; IconFilename: "{app}\Siren.exe"
Name: "{group}\{cm:OpenBrowserShortcut}"; Filename: "http://localhost:8096"; IconFilename: "{app}\Siren.exe"
Name: "{group}\{cm:UninstallProgram,Siren Server}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Siren Server"; Filename: "{sys}\wscript.exe"; Parameters: """{app}\start-background.vbs"""; WorkingDir: "{app}"; IconFilename: "{app}\Siren.exe"; Tasks: desktopicon

[Registry]
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "SirenServer"; ValueData: """{sys}\wscript.exe"" ""{app}\start-background.vbs"""; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{sys}\wscript.exe"; Parameters: """{app}\start-background.vbs"""; WorkingDir: "{app}"; Description: "{cm:LaunchAfterInstall}"; Flags: nowait postinstall skipifsilent

[Code]
procedure StopRunningSiren();
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM Siren.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  StopRunningSiren();
  Result := '';
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    StopRunningSiren();
  end;
end;
