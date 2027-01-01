unit uBridgePosWorldline;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs, System.JSON,
  IdTCPClient, uBridgeConfig, TimApi, TimLogic;

type
  TBridgePosWorldlineController = class
  private
    FLock: TCriticalSection;
    FDllHandle: HMODULE;
    FDllPath: string;
    FCapiVerified: Boolean;
    FLoadError: string;
    FSimCounter: Integer;
    function VerifyDllAndCapi: Boolean;
    function CheckTcpReachable(const Host: string; Port, TimeoutMs: Integer; out ErrMsg: string): Boolean;
    function ParseInvariantAmount(const RawVal: string): Currency;
    procedure PopulateFromTimResult(Json: TJSONObject; const Res: TTimResult);
  public
    constructor Create;
    destructor Destroy; override;

    function IsDllReady: Boolean;
    function GetStatusJson: TJSONObject;
    function ExecuteTransactionJson(ReqBody: TJSONObject): TJSONObject;
  end;

var
  GWorldlineBridge: TBridgePosWorldlineController = nil;

implementation

function GetJsonStr(Obj: TJSONObject; const Key, DefVal: string): string;
var
  V: TJSONValue;
begin
  Result := DefVal;
  if Obj = nil then
    Exit;
  V := Obj.GetValue(Key);
  if V <> nil then
    Result := V.Value;
end;

function GetJsonInt(Obj: TJSONObject; const Key: string; DefVal: Integer): Integer;
begin
  Result := StrToIntDef(Trim(GetJsonStr(Obj, Key, IntToStr(DefVal))), DefVal);
end;

function GetJsonBool(Obj: TJSONObject; const Key: string; DefVal: Boolean): Boolean;
var
  S: string;
begin
  S := UpperCase(Trim(GetJsonStr(Obj, Key, '')));
  if S = '' then
    Exit(DefVal);
  if (S = '1') or (S = 'TRUE') or (S = 'DA') or (S = 'YES') then
    Exit(True);
  if (S = '0') or (S = 'FALSE') or (S = 'NE') or (S = 'NO') then
    Exit(False);
  Result := DefVal;
end;

{ TBridgePosWorldlineController }

constructor TBridgePosWorldlineController.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FDllHandle := 0;
  FCapiVerified := False;
  FLoadError := '';
  FSimCounter := 5000;
  VerifyDllAndCapi;
end;

destructor TBridgePosWorldlineController.Destroy;
begin
  FLock.Enter;
  try
    if FDllHandle <> 0 then
    begin
      FreeLibrary(FDllHandle);
      FDllHandle := 0;
    end;
  finally
    FLock.Leave;
  end;
  FLock.Free;
  inherited Destroy;
end;

function TBridgePosWorldlineController.VerifyDllAndCapi: Boolean;
var
  SettingsObj: TaObject;
  Rc: TaResultCode;
begin
  FLock.Enter;
  try
    try
      if FCapiVerified and (FDllHandle <> 0) then
      Exit(True);

    if GBridgeConfig <> nil then
      FDllPath := GBridgeConfig.BinDir + 'timapi.dll'
    else
      FDllPath := ExtractFilePath(ParamStr(0)) + 'timapi.dll';

    if not FileExists(FDllPath) then
    begin
      FLoadError := 'Datoteka timapi.dll ne obstaja na poti: ' + FDllPath;
      Exit(False);
    end;

    if FDllHandle = 0 then
      FDllHandle := LoadLibraryW(PWideChar(FDllPath));
    if FDllHandle = 0 then
    begin
      FLoadError := SysErrorMessage(GetLastError);
      Exit(False);
    end;

    // Preizkus pravega klica v 32-bitni C-API timapi.dll (ustvari in sprosti settings objekt)
    SettingsObj := nil;
    Rc := ta_terminal_settings_create(SettingsObj);
    if (Rc = ta_c_rc_ok) and (SettingsObj <> nil) then
    begin
      ta_object_release(SettingsObj);
      FCapiVerified := True;
      FLoadError := '';
      Result := True;
    end
    else
    begin
      FLoadError := 'timapi.dll ta_terminal_settings_create vrnil kodo: ' + IntToStr(Rc);
      Result := False;
    end;
    except
      on E: Exception do
      begin
        FLoadError := E.Message;
        Result := False;
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

function TBridgePosWorldlineController.IsDllReady: Boolean;
begin
  Result := VerifyDllAndCapi;
end;

function TBridgePosWorldlineController.CheckTcpReachable(const Host: string; Port, TimeoutMs: Integer; out ErrMsg: string): Boolean;
var
  Probe: TIdTCPClient;
begin
  Result := False;
  ErrMsg := '';
  Probe := TIdTCPClient.Create(nil);
  try
    Probe.Host := Host;
    Probe.Port := Port;
    Probe.ConnectTimeout := TimeoutMs;
    Probe.ReadTimeout := TimeoutMs;
    try
      Probe.Connect;
      Result := Probe.Connected;
      if Probe.Connected then
        Probe.Disconnect;
    except
      on E: Exception do
      begin
        ErrMsg := E.Message;
        Result := False;
      end;
    end;
  finally
    Probe.Free;
  end;
end;

function TBridgePosWorldlineController.ParseInvariantAmount(const RawVal: string): Currency;
var
  FS: TFormatSettings;
  Norm: string;
  D: Double;
begin
  FS := TFormatSettings.Invariant;
  Norm := Trim(StringReplace(RawVal, ',', '.', [rfReplaceAll]));
  if Norm = '' then
    Exit(0);
  if TryStrToFloat(Norm, D, FS) then
    Result := D
  else
    Result := 0;
end;

procedure TBridgePosWorldlineController.PopulateFromTimResult(Json: TJSONObject; const Res: TTimResult);
begin
  Json.AddPair('success', TJSONBool.Create(Res.Success));
  Json.AddPair('responseCode', TJSONNumber.Create(Res.ResponseCode));
  Json.AddPair('statusMessage', Res.StatusMessage);
  Json.AddPair('amount', Res.Amount);
  Json.AddPair('tipAmount', Res.TipAmount);
  Json.AddPair('currency', Res.Currency);
  Json.AddPair('authCode', Res.AuthCode);
  Json.AddPair('acqRef', Res.AcqRef);
  Json.AddPair('cardNumber', Res.CardNumber);
  Json.AddPair('cardName', Res.CardName);
  Json.AddPair('merchantReceipt', Res.MerchantReceipt);
  Json.AddPair('customerReceipt', Res.CustomerReceipt);
  Json.AddPair('transRef', Res.TransRef);
  Json.AddPair('transSeq', Res.TransSeq);
end;

function TBridgePosWorldlineController.GetStatusJson: TJSONObject;
var
  Ready: Boolean;
begin
  Ready := VerifyDllAndCapi;
  Result := TJSONObject.Create;
  Result.AddPair('ok', TJSONBool.Create(Ready));
  Result.AddPair('protocol', 'Worldline / SIX TIM API (timapi.dll C-API)');
  Result.AddPair('dllLoaded', TJSONBool.Create(FDllHandle <> 0));
  Result.AddPair('capiVerified', TJSONBool.Create(FCapiVerified));
  Result.AddPair('dllPath', FDllPath);
  if FLoadError <> '' then
    Result.AddPair('error', FLoadError);
  if GBridgeConfig <> nil then
  begin
    Result.AddPair('defaultPosId', GBridgeConfig.WorldlineDefaultPosId);
    Result.AddPair('defaultHost', GBridgeConfig.WorldlineDefaultHost);
    Result.AddPair('defaultPort', TJSONNumber.Create(GBridgeConfig.WorldlineDefaultPort));
    Result.AddPair('connectTimeoutMs', TJSONNumber.Create(GBridgeConfig.WorldlineConnectTimeoutMs));
  end;
end;

function TBridgePosWorldlineController.ExecuteTransactionJson(ReqBody: TJSONObject): TJSONObject;
var
  UseSim, DllOk: Boolean;
  PosId, Host, Action, InvoiceNum, OrigRef, OrigSeq, ProbeErr, ClosingReceipt: string;
  Port, TimeoutMs, ConnSt, TrxSt, NextId: Integer;
  Amount: Currency;
  Ctrl: TTimController;
  TimRes: TTimResult;
  FS: TFormatSettings;
  StartTick: Cardinal;
begin
  Result := TJSONObject.Create;
  FS := TFormatSettings.Invariant;

  FLock.Enter;
  try
    DllOk := VerifyDllAndCapi;
    UseSim := GetJsonBool(ReqBody, 'useSimulator', False);
    PosId := Trim(GetJsonStr(ReqBody, 'posId', GBridgeConfig.WorldlineDefaultPosId));
    Host := Trim(GetJsonStr(ReqBody, 'host', GBridgeConfig.WorldlineDefaultHost));
    Port := GetJsonInt(ReqBody, 'port', GBridgeConfig.WorldlineDefaultPort);
    if (not SameText(Host, GBridgeConfig.WorldlineDefaultHost)) and (not SameText(Host, '127.0.0.1')) then
      raise Exception.Create('Varnostna zapora: nedovoljen Worldline POS gostitelj (dovoljen le nastavljeni DefaultHost ali 127.0.0.1).');
    TimeoutMs := GetJsonInt(ReqBody, 'connectTimeoutMs', GBridgeConfig.WorldlineConnectTimeoutMs);
    if TimeoutMs < 200 then
      TimeoutMs := 200;
    if TimeoutMs > 10000 then
      TimeoutMs := 10000;

    Action := LowerCase(Trim(GetJsonStr(ReqBody, 'action', 'purchase')));
    Amount := ParseInvariantAmount(GetJsonStr(ReqBody, 'amount', '0'));
    InvoiceNum := Trim(GetJsonStr(ReqBody, 'invoiceNum', 'ZIS-001'));
    OrigRef := Trim(GetJsonStr(ReqBody, 'origRef', ''));
    OrigSeq := Trim(GetJsonStr(ReqBody, 'origSeq', ''));

    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('dllLoaded', TJSONBool.Create(DllOk));
    Result.AddPair('capiVerified', TJSONBool.Create(FCapiVerified));
    Result.AddPair('useSimulator', TJSONBool.Create(UseSim));
    Result.AddPair('posId', PosId);
    Result.AddPair('host', Host);
    Result.AddPair('port', TJSONNumber.Create(Port));
    Result.AddPair('action', Action);

    if UseSim then
    begin
      Inc(FSimCounter);
      NextId := FSimCounter;
      FillChar(TimRes, SizeOf(TimRes), 0);
      TimRes.Success := True;
      TimRes.ResponseCode := ta_c_rc_ok;
      TimRes.StatusMessage := 'OK (SIMULATED WORLDLINE TIM)';
      TimRes.Amount := FloatToStrF(Amount, ffFixed, 15, 2, FS);
      TimRes.TipAmount := '0.00';
      TimRes.Currency := 'EUR';
      TimRes.AuthCode := Format('WL%.4d', [NextId mod 10000]);
      TimRes.AcqRef := FormatDateTime('yyyymmdd', Now) + Format('%.4d', [NextId mod 10000]);
      TimRes.CardNumber := '************8899';
      TimRes.CardName := 'VISA DEBIT';
      TimRes.TransRef := 'WLREF-' + IntToStr(NextId);
      TimRes.TransSeq := IntToStr(NextId);
      TimRes.MerchantReceipt :=
        '=== WORLDLINE SIX TIM (TRGOVEC) ===' + #10 +
        'POS ID: ' + PosId + '  RA?UN: ' + InvoiceNum + #10 +
        'AKCIJA: ' + UpperCase(Action) + #10 +
        'KARTICA: ' + TimRes.CardName + ' ' + TimRes.CardNumber + #10 +
        'ZNESEK: ' + TimRes.Amount + ' EUR' + #10 +
        'AUTH: ' + TimRes.AuthCode + '  REF: ' + TimRes.TransRef + #10 +
        'STATUS: ODOBRENO (SIMULACIJA)' + #10 +
        '===================================';
      TimRes.CustomerReceipt := StringReplace(TimRes.MerchantReceipt, '(TRGOVEC)', '(KUPEC)', []);
      PopulateFromTimResult(Result, TimRes);
      Exit;
    end;

    if not DllOk then
    begin
      Result.AddPair('success', TJSONBool.Create(False));
      Result.AddPair('responseCode', TJSONNumber.Create(ta_c_rc_system_error));
      Result.AddPair('statusMessage', FLoadError);
      Exit;
    end;

    // Hitri TCP pre-check (brez blokade stre?ni?ke niti ob nedosegljivem terminalu na LAN)
    StartTick := GetTickCount;
    if not CheckTcpReachable(Host, Port, TimeoutMs, ProbeErr) then
    begin
      Result.AddPair('success', TJSONBool.Create(False));
      Result.AddPair('responseCode', TJSONNumber.Create(ta_c_rc_api_connect_fail_terminal));
      Result.AddPair('elapsedMs', TJSONNumber.Create(GetTickCount - StartTick));
      Result.AddPair(
        'statusMessage',
        Format('%s (%s:%d nedosegljiv v %d ms: %s)', [
          TimGetResultCodeStr(ta_c_rc_api_connect_fail_terminal),
          Host,
          Port,
          TimeoutMs,
          ProbeErr
        ])
      );
      Exit;
    end;

    Ctrl := TTimController.Create(PosId, Host, Port);
    try
      Ctrl.LogDir := GBridgeConfig.BinDir + 'Logs';
      if Action = 'state' then
      begin
        if Ctrl.Connect and Ctrl.GetTerminalState(ConnSt, TrxSt) then
        begin
          Result.AddPair('success', TJSONBool.Create(True));
          Result.AddPair('connectionStatus', TimGetConnectionStatusStr(ConnSt));
          Result.AddPair('transactionStatus', TimGetStatusStr(TrxSt));
          Result.AddPair('statusMessage', TimGetConnectionStatusStr(ConnSt) + ' / ' + TimGetStatusStr(TrxSt));
        end
        else
        begin
          Result.AddPair('success', TJSONBool.Create(False));
          Result.AddPair('statusMessage', 'Povezava na Worldline terminal ni uspela.');
        end;
      end
      else if Action = 'closing' then
      begin
        ClosingReceipt := '';
        if Ctrl.DailyClosing(ClosingReceipt) then
        begin
          Result.AddPair('success', TJSONBool.Create(True));
          Result.AddPair('merchantReceipt', ClosingReceipt);
          Result.AddPair('statusMessage', 'Zaklju?ek dneva uspe?en.');
        end
        else
        begin
          Result.AddPair('success', TJSONBool.Create(False));
          Result.AddPair('statusMessage', 'Zaklju?ek dneva ni uspel.');
        end;
      end
      else if Action = 'cancel' then
      begin
        Result.AddPair('success', TJSONBool.Create(Ctrl.Cancel));
        Result.AddPair('statusMessage', 'Preklic poslan terminalu.');
      end
      else if Action = 'reversal' then
      begin
        TimRes := Ctrl.Reversal(Amount, OrigRef, OrigSeq);
        PopulateFromTimResult(Result, TimRes);
      end
      else if Action = 'credit' then
      begin
        TimRes := Ctrl.Credit(Amount);
        PopulateFromTimResult(Result, TimRes);
      end
      else
      begin
        TimRes := Ctrl.Purchase(Amount, InvoiceNum);
        PopulateFromTimResult(Result, TimRes);
      end;
    finally
      Ctrl.Disconnect;
      Ctrl.Free;
    end;
  finally
    FLock.Leave;
  end;
end;

end.
