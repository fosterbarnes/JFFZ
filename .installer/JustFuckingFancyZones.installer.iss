; Built by .scripts\buildInstaller.ps1, which passes AppVersion, Arch, BinDir, and the image/license paths.
#ifndef AppVersion
#define AppVersion "0.0.0"
#endif
#ifndef Arch
#define Arch "x64"
#endif
#define AppName "FancyZones"
#define AppExeName "FancyZones.exe"
#define DesktopRuntimeUrl "https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-" + Arch + ".exe"
; Build leftovers and PowerToys AI runtimes FancyZones never loads.
#define PayloadExcludes "*.pdb,*.lib,*.exp,*.ilk,onnxruntime*.dll,DirectML.dll"

[Setup]
AppId=JustFuckingFancyZones-{#Arch}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={autopf}\{#AppName}
UninstallDisplayIcon={app}\{#AppExeName}
OutputDir=Output
OutputBaseFilename=JustFuckingFancyZones-{#Arch}-installer
ArchitecturesAllowed={#Arch == "arm64" ? "arm64" : "x64compatible"}
ArchitecturesInstallIn64BitMode={#Arch == "arm64" ? "arm64" : "x64compatible"}
WizardStyle=modern dark
WizardBackColor=#1B1B1B
WizardImageBackColor=#1B1B1B
WizardSmallImageBackColor=#1B1B1B
SetupIconFile={#SetupIconFile}
WizardImageFile={#WizardImageFile}
WizardSmallImageFile={#WizardSmallImageFile}
LicenseFile={#LicenseFile}
DisableWelcomePage=no
DisableProgramGroupPage=yes
PrivilegesRequired=admin
CloseApplications=yes

[Tasks]
Name: startmenuicon; Description: "Create a Start Menu shortcut"; GroupDescription: "{cm:AdditionalIcons}"
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

; The product exes, Settings, and their dependencies. The .NET runtime is installed separately.
[Files]
Source: "{#BinDir}\*"; DestDir: "{app}"; Excludes: "*.exe,PowerToys.*ModuleInterface.dll,{#PayloadExcludes}"; Flags: ignoreversion
Source: "{#BinDir}\FancyZones.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BinDir}\PowerToys.FancyZones.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BinDir}\PowerToys.FancyZonesEditor.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BinDir}\PowerToys.FancyZonesModuleInterface.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BinDir}\svgs\icon.ico"; DestDir: "{app}\svgs"; Flags: ignoreversion
Source: "{#BinDir}\WinUI3Apps\*"; DestDir: "{app}\WinUI3Apps"; Excludes: "*.exe,{#PayloadExcludes}"; Flags: recursesubdirs ignoreversion
Source: "{#BinDir}\WinUI3Apps\PowerToys.Settings.exe"; DestDir: "{app}\WinUI3Apps"; Flags: ignoreversion

; Runtime host files left by older self-contained installs make the apps ignore the system .NET.
[InstallDelete]
Type: files; Name: "{app}\hostfxr.dll"
Type: files; Name: "{app}\hostpolicy.dll"
Type: files; Name: "{app}\coreclr.dll"
Type: files; Name: "{app}\WinUI3Apps\hostfxr.dll"
Type: files; Name: "{app}\WinUI3Apps\hostpolicy.dll"
Type: files; Name: "{app}\WinUI3Apps\coreclr.dll"

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: startmenuicon
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent runasoriginaluser; Check: not NeedsDesktopRuntime

[Code]
var
  DownloadPage: TDownloadWizardPage;

function HasDesktopRuntime(DotnetDir: String): Boolean;
var
  FindRec: TFindRec;
begin
  Result := FindFirst(DotnetDir + '\shared\Microsoft.WindowsDesktop.App\10.*', FindRec);
  if Result then
    FindClose(FindRec);
end;

// Native .NET lives in Program Files\dotnet; the x64 build on an arm64 PC needs the runtime in dotnet\x64.
function NeedsDesktopRuntime: Boolean;
var
  Root: String;
begin
  Root := ExpandConstant('{commonpf64}\dotnet');
  if ('{#Arch}' = 'x64') and IsArm64 then
    Root := Root + '\x64';
  Result := not HasDesktopRuntime(Root);
end;

procedure InitializeWizard;
begin
  WizardForm.LicenseAcceptedRadio.Checked := True;
  DownloadPage := CreateDownloadPage(SetupMessage(msgWizardPreparing), SetupMessage(msgPreparingDesc), nil);
end;

// Downloads and installs the .NET 10 Desktop Runtime before copying files when it is missing.
function NextButtonClick(CurPageID: Integer): Boolean;
var
  ResultCode: Integer;
begin
  Result := True;
  if (CurPageID <> wpReady) or not NeedsDesktopRuntime then
    Exit;
  DownloadPage.Clear;
  DownloadPage.Add('{#DesktopRuntimeUrl}', 'desktopRuntime.exe', '');
  DownloadPage.Show;
  try
    try
      DownloadPage.Download;
      DownloadPage.SetText('Installing .NET Desktop Runtime 10...', '');
      Result := Exec(ExpandConstant('{tmp}\desktopRuntime.exe'), '/install /quiet /norestart', '',
        SW_SHOW, ewWaitUntilTerminated, ResultCode) and ((ResultCode = 0) or (ResultCode = 1638) or (ResultCode = 3010));
      if not Result then
        SuppressibleMsgBox('Installing the .NET Desktop Runtime failed (code ' + IntToStr(ResultCode) + ').',
          mbCriticalError, MB_OK, IDOK)
      else if (ResultCode <> 3010) and NeedsDesktopRuntime then
      begin
        Result := False;
        SuppressibleMsgBox('The .NET Desktop Runtime installed but is not available yet. Restart Windows and run setup again.',
          mbCriticalError, MB_OK, IDOK);
      end;
    except
      Result := False;
      SuppressibleMsgBox(AddPeriod(GetExceptionMessage), mbCriticalError, MB_OK, IDOK);
    end;
  finally
    DownloadPage.Hide;
  end;
end;
