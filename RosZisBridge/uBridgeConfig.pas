unit uBridgeConfig;

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.SyncObjs;

type
  TBridgeLogProc = procedure(const Category, Msg: string) of object;

  TBridgeConfig = class
  public
    BinDir: string;
    IniFilePath: string;
    HttpHost: string;
    HttpPort: Integer;
    SharedSecret: string;
    AllowedOriginsCsv: string;

    Ihis2DllPath: string;
    IhisDefaultServer: string;
    IhisDefaultPort: Integer;

    IkLibDllPath: string;
    RosIkBridgeDllPath: string;
    DefaultCertPath: string;
    DefaultCertPass: string;
    IkOkolje: string;

    PaytenSimEnabled: Boolean;
    PaytenSimPort: Integer;
    PaytenDefaultHost: string;
    PaytenDefaultPort: Integer;
    PaytenDefaultCashierId: string;

    WorldlineDefaultPosId: string;
    WorldlineDefaultHost: string;
    WorldlineDefaultPort: Integer;
    WorldlineConnectTimeoutMs: Integer;

    constructor Create;
    procedure Load;
    function ResolveBinPath(const RelOrAbs: string): string;
    function IsOriginAllowed(const OriginHeader: string): Boolean;
  end;

var
  GBridgeConfig: TBridgeConfig = nil;
  GBridgeLogCallback: TBridgeLogProc = nil;

procedure BridgeLog(const Category, Msg: string);

implementation

var
  GLogLock: TCriticalSection = nil;

procedure BridgeLog(const Category, Msg: string);
var
  Cb: TBridgeLogProc;
  LogFile: string;
  Line: string;
  Bytes: TBytes;
  FS: TFileStream;
begin
  Cb := GBridgeLogCallback;
  if Assigned(Cb) then
  begin
    try
      Cb(Category, Msg);
    except
    end;
  end;

  if (GBridgeConfig <> nil) and (GLogLock <> nil) then
  begin
    GLogLock.Enter;
    try
      try
        LogFile := IncludeTrailingPathDelimiter(GBridgeConfig.BinDir) + 'RosZisBridge.log';
        Line := FormatDateTime('dd.mm.yyyy hh:nn:ss.zzz', Now) + ' [' + Category + '] ' + Msg + sLineBreak;
        Bytes := TEncoding.UTF8.GetBytes(Line);
        if FileExists(LogFile) then
          FS := TFileStream.Create(LogFile, fmOpenReadWrite or fmShareDenyNone)
        else
          FS := TFileStream.Create(LogFile, fmCreate or fmShareDenyNone);
        try
          FS.Seek(0, soEnd);
          if Length(Bytes) > 0 then
            FS.WriteBuffer(Bytes[0], Length(Bytes));
        finally
          FS.Free;
        end;
      except
      end;
    finally
      GLogLock.Leave;
    end;
  end;
end;

{ TBridgeConfig }

constructor TBridgeConfig.Create;
begin
  inherited Create;
  BinDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  IniFilePath := BinDir + 'RosZisBridge.ini';
  Load;
end;

function TBridgeConfig.ResolveBinPath(const RelOrAbs: string): string;
var
  Trimmed: string;
begin
  Trimmed := Trim(RelOrAbs);
  if Trimmed = '' then
    Exit('');
  if (Length(Trimmed) >= 2) and (Trimmed[2] = ':') then
    Result := Trimmed
  else if Trimmed.StartsWith('\\') then
    Result := Trimmed
  else
    Result := BinDir + Trimmed;
end;

procedure TBridgeConfig.Load;
var
  Ini: TMemIniFile;
  TplPath: string;
begin
  if not FileExists(IniFilePath) then
  begin
    TplPath := BinDir + '..\RosZisBridge.template.ini';
    if FileExists(TplPath) then
    begin
      try
        TFileStream.Create(IniFilePath, fmCreate).Free;
        with TStringList.Create do
        try
          LoadFromFile(TplPath);
          SaveToFile(IniFilePath);
        finally
          Free;
        end;
      except
      end;
    end;
  end;

  Ini := TMemIniFile.Create(IniFilePath);
  try
    // Strogo vezano na loopback 127.0.0.1 zaradi varnosti lokalnega mostu
    HttpHost := '127.0.0.1';
    HttpPort := Ini.ReadInteger('SERVER', 'Port', 17443);
    SharedSecret := Trim(Ini.ReadString('SERVER', 'SharedSecret', 'RosZisBridge_Dev_HMAC_Secret_2026!'));
    if SharedSecret = '' then
      SharedSecret := 'RosZisBridge_Dev_HMAC_Secret_2026!';
    AllowedOriginsCsv := Trim(Ini.ReadString('SERVER', 'AllowedOrigins', 'http://localhost:4100,http://127.0.0.1:4100'));

    Ihis2DllPath := ResolveBinPath(Ini.ReadString('IHIS2', 'DllPath', 'IHIS2.dll'));
    IhisDefaultServer := Trim(Ini.ReadString('IHIS2', 'DefaultServer', ''));
    IhisDefaultPort := Ini.ReadInteger('IHIS2', 'DefaultPort', -1);

    IkLibDllPath := ResolveBinPath(Ini.ReadString('IKLIB', 'IkLibDllPath', 'IKLib.dll'));
    RosIkBridgeDllPath := ResolveBinPath(Ini.ReadString('IKLIB', 'AdapterDllPath', 'RosIkBridge.dll'));
    DefaultCertPath := ResolveBinPath(Ini.ReadString('IKLIB', 'DefaultCertPath', 'dev-test-cert.p12'));
    DefaultCertPass := Ini.ReadString('IKLIB', 'DefaultCertPass', 'RosDevTest2026!');
    IkOkolje := Trim(Ini.ReadString('IKLIB', 'Okolje', 'Test'));

    PaytenSimEnabled := Ini.ReadInteger('POS_PAYTEN', 'SimulatorEnabled', 1) <> 0;
    PaytenSimPort := Ini.ReadInteger('POS_PAYTEN', 'SimulatorPort', 18250);
    PaytenDefaultHost := Trim(Ini.ReadString('POS_PAYTEN', 'DefaultHost', '127.0.0.1'));
    PaytenDefaultPort := Ini.ReadInteger('POS_PAYTEN', 'DefaultPort', PaytenSimPort);
    PaytenDefaultCashierId := Trim(Ini.ReadString('POS_PAYTEN', 'DefaultCashierId', '01'));

    WorldlineDefaultPosId := Trim(Ini.ReadString('POS_WORLDLINE', 'DefaultPosId', 'POS01'));
    WorldlineDefaultHost := Trim(Ini.ReadString('POS_WORLDLINE', 'DefaultHost', '192.168.3.240'));
    WorldlineDefaultPort := Ini.ReadInteger('POS_WORLDLINE', 'DefaultPort', 8080);
    WorldlineConnectTimeoutMs := Ini.ReadInteger('POS_WORLDLINE', 'ConnectTimeoutMs', 1500);
  finally
    Ini.Free;
  end;
end;

function TBridgeConfig.IsOriginAllowed(const OriginHeader: string): Boolean;
var
  CleanOrigin: string;
  Parts: TArray<string>;
  Item: string;
begin
  CleanOrigin := LowerCase(Trim(OriginHeader));
  if CleanOrigin = '' then
    Exit(True);
  if AllowedOriginsCsv = '*' then
    Exit(True);
  Parts := AllowedOriginsCsv.Split([',', ';']);
  for Item in Parts do
  begin
    if LowerCase(Trim(Item)) = CleanOrigin then
      Exit(True);
  end;
  Result := False;
end;

initialization
  GLogLock := TCriticalSection.Create;

finalization
  FreeAndNil(GBridgeConfig);
  FreeAndNil(GLogLock);

end.
