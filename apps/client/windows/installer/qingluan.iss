; 青鸾 Windows 安装程序。构建前先执行 flutter build windows --release，
; 再用 scripts/build-windows-installer.ps1 传入版本、Release 目录和输出目录。
#ifndef AppVersion
  #error AppVersion is required
#endif
#ifndef ReleaseDir
  #error ReleaseDir 未定义
#endif
#ifndef OutputDir
  #error OutputDir 未定义
#endif

#define AppName "青鸾"
#define AppExeName "qingluan.exe"
#define AppId "{{9EF75D41-6EC2-4338-BE5F-7877CF62A4E8}"

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Qingluan
DefaultDirName={autopf}\Qingluan
UsePreviousAppDir=yes
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
UsePreviousPrivileges=yes
OutputDir={#OutputDir}
OutputBaseFilename=Qingluan-{#AppVersion}-x64-setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务："; Flags: unchecked

[Files]
Source: "{#ReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

; 用户数据位于各 Windows 用户的 %APPDATA%\Qingluan，不写入安装目录。
; 卸载不删除用户数据。安装完成后从开始菜单启动，避免继承安装程序权限。

[Code]
function InitializeSetup: Boolean;
var
  UninstallKey: String;
  OtherScopeInstalled: Boolean;
begin
  UninstallKey := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' +
    ExpandConstant('{#AppId}') + '_is1';
  if IsAdminInstallMode then
    OtherScopeInstalled := RegKeyExists(HKCU64, UninstallKey)
  else
    OtherScopeInstalled := RegKeyExists(HKLM64, UninstallKey);

  Result := not OtherScopeInstalled;
  if not Result then
  begin
    Log('Installation blocked: Qingluan exists in the other installation scope.');
    SuppressibleMsgBox(
      '检测到另一安装范围已安装青鸾。请先卸载原安装，再选择新的安装范围。用户数据将保留。',
      mbError, MB_OK, IDOK);
  end;
end;
