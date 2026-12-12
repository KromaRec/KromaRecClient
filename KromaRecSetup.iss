; Adapted from the RecFlare master installer workflow at beff81c.
; Build via scripts\Build-Installer.ps1.
#include "stage\checksums.iss"

[Setup]
AppId={{B6032AF7-9C25-49D8-9438-D04386181656}
AppName=KromaRec Client
AppPublisher=KromaRec
AppVersion=0.5.8
AppSupportURL=https://github.com/KromaRec/KromaRecClient
DefaultDirName={code:ExistingGame}
AppendDefaultDirName=no
DisableProgramGroupPage=yes
DisableDirPage=no
DirExistsWarning=no
UsePreviousAppDir=yes
PrivilegesRequired=lowest
MinVersion=10.0.17763
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
OutputBaseFilename=KromaRecSetup-20230414
OutputDir=Output
SolidCompression=yes
CloseApplications=yes
CloseApplicationsFilter=RecRoom.exe
RestartApplications=no
AppMutex=KromaRecClientSetup
SetupMutex=KromaRecClientInstaller

[Files]
Source: "stage\Test-LocalGame.ps1"; Flags: dontcopy
Source: "stage\Test-InteropBindings.ps1"; Flags: dontcopy
Source: "stage\loader-core-sha256.json"; Flags: dontcopy
#include "stage\loader-files.iss"
Source: "stage\loader.owner"; DestDir: "{app}\BepInEx"; DestName: "kromarec-loader.owner"; Flags: ignoreversion; Check: InstallLoader
Source: "stage\loader.sha256"; Flags: dontcopy
Source: "stage\KromaRec.Patch.dll"; DestDir: "{app}\BepInEx\plugins"; Flags: ignoreversion; BeforeInstall: BackupPatch; AfterInstall: VerifyInstalledPatch
Source: "stage\installed.sha256"; DestDir: "{app}\KromaRec-backups"; Flags: ignoreversion; AfterInstall: VerifyReceipt

[Code]
var
  BackendPage, PhotonPage: TInputQueryWizardPage;
  OwnLoader: Boolean;

function ExistingGame(Param: String): String;
var
  Candidate: String;
begin
  Result := ExpandConstant('{userprofile}\Games\KromaRec-20230414');
  Candidate := GetEnv('RECROOM_PATH');
  if (Candidate <> '') and FileExists(AddBackslash(Candidate) + 'RecRoom.exe') then
    Result := Candidate
  else if not FileExists(AddBackslash(Result) + 'RecRoom.exe') and
          FileExists('C:\Games\KromaRec-20230414\RecRoom.exe') then
    Result := 'C:\Games\KromaRec-20230414';
end;

function InstallLoader: Boolean;
begin
  Result := OwnLoader;
end;

procedure BackupPatch;
var
  Target, Folder, Digest, Backup, Receipt, Version: String;
  RecordText: AnsiString;
  I: Integer;
begin
  Target := ExpandConstant('{app}\BepInEx\plugins\KromaRec.Patch.dll');
  if not FileExists(Target) then Exit;
  Digest := Lowercase(GetSHA256OfFile(Target));
  if SameText(Digest, '{#PatchSHA256}') then Exit;
  Folder := ExpandConstant('{app}\KromaRec-backups\');
  Backup := Folder + Digest + '.bin';
  if not ForceDirectories(Folder) then RaiseException('Cannot create backup directory.');
  if not FileExists(Backup) then
    if not FileCopy(Target, Backup, True) then RaiseException('Cannot back up patch.');
  if not SameText(GetSHA256OfFile(Backup), Digest) then RaiseException('Backup hash mismatch.');
  if not LoadStringFromFile(Folder + 'installed.sha256', RecordText) then Exit;
  Receipt := Trim(String(RecordText));
  Version := Copy(Receipt, 1, Pos(' ', Receipt) - 1);
  if (Length(Version) < 1) or (Length(Version) > 32) or (Receipt <> Version + ' ' + Digest) then Exit;
  for I := 1 to Length(Version) do
    if Pos(Version[I], '0123456789.') = 0 then Exit;
  if not SaveStringToFile(Folder + 'previous.sha256', RecordText, False) then
    RaiseException('Cannot save previous receipt.');
end;

procedure VerifyInstalledPatch;
begin
  if not SameText(GetSHA256OfFile(ExpandConstant('{app}\BepInEx\plugins\KromaRec.Patch.dll')), '{#PatchSHA256}') then
    RaiseException('The installed KromaRec patch failed its SHA-256 check.');
end;

procedure VerifyReceipt;
var
  RecordText: AnsiString;
begin
  if not LoadStringFromFile(ExpandConstant('{app}\KromaRec-backups\installed.sha256'), RecordText) then
    RaiseException('Installed receipt is missing.');
  if Trim(String(RecordText)) <> '0.5.8 ' + Lowercase('{#PatchSHA256}') then
    RaiseException('Installed receipt does not match the patch.');
end;

procedure InitializeWizard;
begin
  BackendPage := CreateInputQueryPage(wpSelectDir, 'KromaRec backend',
    'Use HTTPS or http://ns.rec.test:8080 for isolated test accounts only.',
    'Setup preserves the existing KromaRec configuration during repair. Edit that file to change servers after installation.');
  BackendPage.Add('Discovery origin:', False);
  BackendPage.Add('Match origin (optional):', False);
  PhotonPage := CreateInputQueryPage(BackendPage.ID, 'KromaRec Photon',
    'Enter the Luxon server details.', 'Use the values configured by your server operator.');
  PhotonPage.Add('Photon NameServer host:', False);
  PhotonPage.Add('Photon UDP port:', False);
  PhotonPage.Add('Photon region:', False);
  PhotonPage.Add('Photon Realtime UUID:', False);
  BackendPage.Values[0] := 'http://ns.rec.test:8080';
  BackendPage.Values[1] := '';
  PhotonPage.Values[0] := '192.168.1.219';
  PhotonPage.Values[1] := '5058';
  PhotonPage.Values[2] := 'eu';
  PhotonPage.Values[3] := '7a6eafd9-8a49-47bd-98da-c743525a3e72';
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := ((PageID = BackendPage.ID) or (PageID = PhotonPage.ID)) and
    FileExists(ExpandConstant('{app}\BepInEx\config\net.kromarec.patch.cfg'));
end;

function ContainsOnly(const Value, Chars: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Value = '' then Exit;
  for I := 1 to Length(Value) do
    if Pos(Value[I], Chars) = 0 then Exit;
  Result := True;
end;

function IsPort(const Value: String): Boolean;
var
  Port: Integer;
begin
  Port := StrToIntDef(Value, 0);
  Result := ContainsOnly(Value, '0123456789') and (Port >= 1) and (Port <= 65535);
end;

function IsHost(const Value: String): Boolean;
var
  Rest, LabelPart: String;
  Dot: Integer;
begin
  Result := False;
  if (Length(Value) < 1) or (Length(Value) > 253) or (Value[Length(Value)] = '.') then Exit;
  Rest := Lowercase(Value);
  repeat
    Dot := Pos('.', Rest);
    if Dot = 0 then begin
      LabelPart := Rest;
      Rest := '';
    end else begin
      LabelPart := Copy(Rest, 1, Dot - 1);
      Delete(Rest, 1, Dot);
    end;
    if not ContainsOnly(LabelPart, 'abcdefghijklmnopqrstuvwxyz0123456789-') then Exit;
    if (Length(LabelPart) > 63) or (LabelPart[1] = '-') or (LabelPart[Length(LabelPart)] = '-') then Exit;
  until Dot = 0;
  Result := True;
end;

function IsHttpsOrigin(const Value: String): Boolean;
var
  Authority: String;
  Colon: Integer;
begin
  Result := False;
  if Pos('https://', Lowercase(Value)) <> 1 then Exit;
  Authority := Copy(Value, 9, Length(Value));
  if Authority = '' then Exit;
  if Authority[Length(Authority)] = '/' then SetLength(Authority, Length(Authority) - 1);
  Colon := Pos(':', Authority);
  if Colon > 0 then begin
    if not IsPort(Copy(Authority, Colon + 1, Length(Authority))) then Exit;
    SetLength(Authority, Colon - 1);
  end;
  Result := IsHost(Authority);
end;

function IsAppId(const Value: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (Length(Value) <> 36) or (Value = '00000000-0000-0000-0000-000000000000') then Exit;
  for I := 1 to Length(Value) do
    if (I = 9) or (I = 14) or (I = 19) or (I = 24) then begin
      if Value[I] <> '-' then Exit;
    end else if Pos(Value[I], '0123456789abcdef') = 0 then Exit;
  Result := True;
end;

function ValidServicePair: Boolean;
begin
  if BackendPage.Values[0] = 'http://ns.rec.test:8080' then
    Result := (BackendPage.Values[1] = '') or (BackendPage.Values[1] = 'http://match.rec.test:8080') or (BackendPage.Values[1] = 'https://match.rec.test')
  else
    Result := IsHttpsOrigin(BackendPage.Values[0]) and
      ((BackendPage.Values[1] = '') or IsHttpsOrigin(BackendPage.Values[1]));
end;

function ServerError: String;
begin
  Result := '';
  if not ValidServicePair then
    Result := 'Use HTTPS origins or the isolated local pair documented in README.md.'
  else if not IsHost(PhotonPage.Values[0]) or not IsPort(PhotonPage.Values[1]) then
    Result := 'Enter a Photon DNS name or IPv4 address and a UDP port from 1 to 65535.'
  else if (Length(PhotonPage.Values[2]) < 2) or (Length(PhotonPage.Values[2]) > 16) or
          not ContainsOnly(PhotonPage.Values[2], 'abcdefghijklmnopqrstuvwxyz0123456789-') then
    Result := 'Enter a region with 2 to 16 lowercase letters, digits or hyphens.'
  else if not IsAppId(PhotonPage.Values[3]) then
    Result := 'Enter the nonzero lowercase Realtime UUID configured in KromaRec.';
end;

function VerifyGameFile(const RelativePath, Expected: String): String;
var
  Path: String;
begin
  Result := '';
  Path := AddBackslash(ExpandConstant('{app}')) + RelativePath;
  if not FileExists(Path) then
    Result := 'Missing 20230414 game file: ' + RelativePath
  else if not SameText(GetSHA1OfFile(Path), Expected) then
    Result := 'Wrong game build or damaged file: ' + RelativePath + '. Restore Steam depot 471711 manifest 6426603215211043630.';
end;

function VerifyGame: String;
var
  Args: String;
  Status: Integer;
begin
  Result := 'PowerShell compatibility check failed. Check local script policy and run scripts\Test-LocalGame.ps1 -GamePath "<game folder>" -RequireInterop from the source archive for details.';
  ExtractTemporaryFile('Test-LocalGame.ps1');
  ExtractTemporaryFile('Test-InteropBindings.ps1');
  ExtractTemporaryFile('loader-core-sha256.json');
  Args := '-NoProfile -NonInteractive -File "' + ExpandConstant('{tmp}\Test-LocalGame.ps1') +
    '" -GamePath "' + ExpandConstant('{app}') + '"';
#ifdef RecRoomExeSHA1
  if DirExists(ExpandConstant('{app}\BepInEx\interop')) then Args := Args + ' -RequireInterop';
#else
  Args := Args + ' -RequireInterop';
#endif
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Args, '', SW_HIDE, ewWaitUntilTerminated, Status) then Exit;
  if Status <> 0 then Exit;
  Result := '';
#ifdef RecRoomExeSHA1
  Result := VerifyGameFile('RecRoom.exe', '{#RecRoomExeSHA1}');
  if Result = '' then Result := VerifyGameFile('GameAssembly.dll', '{#GameAssemblySHA1}');
  if Result = '' then Result := VerifyGameFile('UnityPlayer.dll', '{#UnityPlayerSHA1}');
  if Result = '' then Result := VerifyGameFile('RecRoom_Data\il2cpp_data\Metadata\global-metadata.dat', '{#GlobalMetadataSHA1}');
#endif
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Problem: String;
begin
  Problem := '';
  if (CurPageID = wpSelectDir) and not FileExists(AddBackslash(WizardDirValue) + 'RecRoom.exe') then
    Problem := 'Choose the existing Rec Room directory.';
  if CurPageID = BackendPage.ID then begin
    if not ValidServicePair then
      Problem := 'Check the discovery and match origins.';
  end;
  if CurPageID = PhotonPage.ID then Problem := ServerError;
  Result := Problem = '';
  if not Result then SuppressibleMsgBox(Problem, mbError, MB_OK, IDOK);
end;

function VerifyExternalLoader: String;
var
  Lines: TArrayOfString;
  I: Integer;
  RelativePath, FilePath: String;
begin
  Result := 'Could not read the pinned BepInEx checksums.';
  ExtractTemporaryFile('loader.sha256');
  if not LoadStringsFromFile(ExpandConstant('{tmp}\loader.sha256'), Lines) then Exit;
  if GetArrayLength(Lines) = 0 then Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do begin
    RelativePath := Copy(Lines[I], 66, Length(Lines[I]));
    FilePath := AddBackslash(ExpandConstant('{app}')) + RelativePath;
    Result := 'Existing loader differs from BepInEx 6.0.0-pre.2 IL2CPP: ' + RelativePath +
      '. Select a clean 20230414 copy or restore the pinned loader.';
    if not FileExists(FilePath) then Exit;
    if not SameText(GetSHA256OfFile(FilePath), Copy(Lines[I], 1, 64)) then Exit;
  end;
  Result := '';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  AppDir: String;
begin
  OwnLoader := False;
  Result := VerifyGame;
  if Result <> '' then Exit;
  AppDir := AddBackslash(ExpandConstant('{app}'));
  if FileExists(AppDir + 'BepInEx\plugins\RecNetPlugin.dll') or
     FileExists(AppDir + 'BepInEx\plugins\RecFlare.dll') then begin
    Result := 'A RecFlare plugin is installed. Move it out of BepInEx\plugins before continuing.';
    Exit;
  end;

  OwnLoader := FileExists(AppDir + 'BepInEx\kromarec-loader.owner');
  if not OwnLoader then begin
    if FileExists(AppDir + 'winhttp.dll') or FileExists(AppDir + 'doorstop_config.ini') or
       DirExists(AppDir + 'BepInEx\core') or DirExists(AppDir + 'dotnet') then
      Result := VerifyExternalLoader
    else
      OwnLoader := True;
    if Result <> '' then Exit;
  end;

  if not FileExists(AppDir + 'BepInEx\config\net.kromarec.patch.cfg') then
    Result := ServerError;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Cfg, ConfigDir, ConfigPath, Temporary: String;
begin
  if CurStep <> ssPostInstall then Exit;
  ConfigDir := ExpandConstant('{app}\BepInEx\config');
  ConfigPath := AddBackslash(ConfigDir) + 'net.kromarec.patch.cfg';
  if FileExists(ConfigPath) then Exit;
  Cfg := '[General]' + #13#10 + 'Enabled = true' + #13#10 + 'Debug = true' + #13#10#13#10 +
    '[Backend]' + #13#10 + 'BaseUrl = ' + BackendPage.Values[0] + #13#10 +
    'MatchUrl = ' + BackendPage.Values[1] + #13#10#13#10 +
    '[Photon]' + #13#10 + 'NameServerHost = ' + PhotonPage.Values[0] + #13#10 +
    'NameServerPort = ' + PhotonPage.Values[1] + #13#10 + 'Region = ' + PhotonPage.Values[2] + #13#10 +
    'RealtimeAppId = ' + PhotonPage.Values[3] + #13#10#13#10 +
    '[Analytics]' + #13#10 + 'DisableTelemetry = true' + #13#10;
  Temporary := ConfigPath + '.kromarec-setup.tmp';
  if not ForceDirectories(ConfigDir) or not SaveStringToFile(Temporary, Cfg, False) then
    RaiseException('Could not write the KromaRec configuration. Check the game directory permissions.');
  if not RenameFile(Temporary, ConfigPath) then begin
    DeleteFile(Temporary);
    if not FileExists(ConfigPath) then
      RaiseException('Could not finalize the KromaRec configuration.');
  end;
end;
