unit uBridgePosPayten;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.JSON,
  uBridgeConfig, uEcrConsts, uEcrTransport, uEcrProtocol, uEcrMockServer;

type
  TBridgePosPaytenController = class
  private
    FLock: TCriticalSection;
    FMockServer: TEcrMockServer;
    FTempMessages: TStringList;
    procedure HandleDisplayMessage(Sender: TObject; const Msg: string);
    function ParseInvariantAmount(const RawVal: string): Currency;
  public
    constructor Create;
    destructor Destroy; override;

    function IsSimulatorActive: Boolean;
    function GetStatusJson: TJSONObject;
    function ExecuteTransactionJson(ReqBody: TJSONObject): TJSONObject;
  end;

var
  GPaytenBridge: TBridgePosPaytenController = nil;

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

{ TBridgePosPaytenController }

constructor TBridgePosPaytenController.Create;
var
  SimPort: Integer;
  SimOn: Boolean;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FTempMessages := TStringList.Create;
  SimPort := 18250;
  SimOn := True;
  if GBridgeConfig <> nil then
  begin
    SimPort := GBridgeConfig.PaytenSimPort;
    SimOn := GBridgeConfig.PaytenSimEnabled;
  end;
  FMockServer := TEcrMockServer.Create(SimPort);
  if SimOn then
  begin
    try
      FMockServer.Start;
    except
      on E: Exception do
        BridgeLog('PAYTEN-SIM', 'Napaka ob zagonu ECR250a simulatorja: ' + E.Message);
    end;
  end;
end;

destructor TBridgePosPaytenController.Destroy;
begin
  FreeAndNil(FMockServer);
  FreeAndNil(FTempMessages);
  FreeAndNil(FLock);
  inherited Destroy;
end;

function TBridgePosPaytenController.IsSimulatorActive: Boolean;
begin
  Result := (FMockServer <> nil) and FMockServer.IsActive;
end;

procedure TBridgePosPaytenController.HandleDisplayMessage(Sender: TObject; const Msg: string);
begin
  if (FTempMessages <> nil) and (Trim(Msg) <> '') then
    FTempMessages.Add(Trim(Msg));
end;

function TBridgePosPaytenController.ParseInvariantAmount(const RawVal: string): Currency;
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

function TBridgePosPaytenController.GetStatusJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('ok', TJSONBool.Create(True));
  Result.AddPair('protocol', 'Payten / Ingenico ECR250a TCP/IP');
  Result.AddPair('simulatorActive', TJSONBool.Create(IsSimulatorActive));
  if FMockServer <> nil then
  begin
    Result.AddPair('simulatorHost', '127.0.0.1');
    Result.AddPair('simulatorPort', TJSONNumber.Create(FMockServer.Port));
    Result.AddPair('simulatorTxCount', TJSONNumber.Create(FMockServer.TxCounter - 1000));
    Result.AddPair('lastSimulatorRrn', FMockServer.LastRrn);
  end;
  if GBridgeConfig <> nil then
  begin
    Result.AddPair('defaultHost', GBridgeConfig.PaytenDefaultHost);
    Result.AddPair('defaultPort', TJSONNumber.Create(GBridgeConfig.PaytenDefaultPort));
  end;
end;

function TBridgePosPaytenController.ExecuteTransactionJson(ReqBody: TJSONObject): TJSONObject;
var
  UseSim: Boolean;
  Host, TransType, Reference, CashierId, RrnRef: string;
  Port: Integer;
  Amount: Currency;
  Transport: IEcrTransport;
  Proto: TEcrProtocol;
  Resp: TEcrResponse;
  MsgArr: TJSONArray;
  I: Integer;
  FS: TFormatSettings;
begin
  Result := TJSONObject.Create;
  FS := TFormatSettings.Invariant;

  FLock.Enter;
  try
    UseSim := GetJsonBool(ReqBody, 'useSimulator', True);
    if UseSim then
    begin
      if (FMockServer <> nil) and (not FMockServer.IsActive) then
        FMockServer.Start;
      Host := '127.0.0.1';
      if FMockServer <> nil then
        Port := FMockServer.Port
      else
        Port := 18250;
    end
    else
    begin
      Host := Trim(GetJsonStr(ReqBody, 'host', GBridgeConfig.PaytenDefaultHost));
      Port := GetJsonInt(ReqBody, 'port', GBridgeConfig.PaytenDefaultPort);
      if (not SameText(Host, GBridgeConfig.PaytenDefaultHost)) and (not SameText(Host, '127.0.0.1')) then
        raise Exception.Create('Varnostna zapora: nedovoljen POS gostitelj (dovoljen le nastavljeni DefaultHost ali 127.0.0.1).');
    end;

    TransType := LowerCase(Trim(GetJsonStr(ReqBody, 'transType', '1')));
    Amount := ParseInvariantAmount(GetJsonStr(ReqBody, 'amount', '0'));
    Reference := Trim(GetJsonStr(ReqBody, 'reference', '000001'));
    CashierId := Trim(GetJsonStr(ReqBody, 'cashierId', GBridgeConfig.PaytenDefaultCashierId));
    RrnRef := Trim(GetJsonStr(ReqBody, 'rrn', ''));

    FTempMessages.Clear;
    Transport := TTcpTransport.Create(Host, Port);
    Proto := TEcrProtocol.Create(Transport);
    Resp := nil;
    try
      Proto.CashierID := AnsiString(CashierId);
      Proto.RRNreferenca := RrnRef;
      Proto.OnDisplayMessage := HandleDisplayMessage;

      try
        Transport.Connect;
        if (TransType = '1') or (TransType = '01') or (TransType = 'sale') or (TransType = 'purchase') then
          Resp := Proto.Sale(Amount, AnsiString(Reference), '978')
        else if (TransType = '10') or (TransType = 'void') or (TransType = 'storno') then
          Resp := Proto.VoidTransaction(Amount, AnsiString(Reference))
        else if (TransType = '5') or (TransType = '05') or (TransType = 'refund') then
          Resp := Proto.Refund(Amount, AnsiString(Reference))
        else if (TransType = '30') or (TransType = 'settlement') or (TransType = 'closing') then
          Resp := Proto.Settlement
        else if (TransType = '0') or (TransType = '00') or (TransType = 'init') then
          Resp := Proto.Init
        else
          Resp := Proto.Sale(Amount, AnsiString(Reference), '978');
      finally
        try
          Transport.Disconnect;
        except
        end;
      end;

      MsgArr := TJSONArray.Create;
      for I := 0 to FTempMessages.Count - 1 do
        MsgArr.Add(FTempMessages[I]);

      Result.AddPair('ok', TJSONBool.Create(True));
      Result.AddPair('useSimulator', TJSONBool.Create(UseSim));
      Result.AddPair('host', Host);
      Result.AddPair('port', TJSONNumber.Create(Port));
      Result.AddPair('displayMessages', MsgArr);

      if Resp <> nil then
      begin
        Result.AddPair('success', TJSONBool.Create(Resp.Success));
        Result.AddPair('responseCode', Resp.ResponseCode);
        Result.AddPair('textResponse', Resp.TextResponse);
        Result.AddPair('companyName', Resp.CompanyName);
        Result.AddPair('cardNumber', Resp.CardNumber);
        Result.AddPair('cardholderName', Resp.CardholderName);
        Result.AddPair('transactionNumber', Resp.TransactionNumber);
        Result.AddPair('sequentialNumber', Resp.SequentialNumber);
        Result.AddPair('batchNumber', Resp.BatchNumber);
        Result.AddPair('rrn', Resp.RRN);
        Result.AddPair('authCode', Resp.AuthorizationCode);
        Result.AddPair('tid', Resp.TIDNumber);
        Result.AddPair('mid', Resp.MIDNumber);
        Result.AddPair('acquirerName', Resp.AcquirerName);
        Result.AddPair('transactionDate', Resp.TransactionDate);
        Result.AddPair('transactionTime', Resp.TransactionTime);
        Result.AddPair('outputAmount', FloatToStrF(Resp.GetAmountValue(Resp.TransactionAmount1), ffFixed, 15, 2, FS));
        Result.AddPair('tipAmount', FloatToStrF(Resp.GetAmountValue(Resp.TransactionAmount2), ffFixed, 15, 2, FS));
        Result.AddPair('emvAid', Resp.EMV_DF_AID);
        Result.AddPair('emvApn', Resp.EMV_APN);
        Result.AddPair('slipText', Resp.FormattedTextToPrint);
        Result.AddPair('rawError', '');
      end
      else
      begin
        Result.AddPair('success', TJSONBool.Create(False));
        Result.AddPair('rawError', 'Prazen odgovor protokola.');
      end;
    except
      on E: Exception do
      begin
        Result.AddPair('ok', TJSONBool.Create(True));
        Result.AddPair('success', TJSONBool.Create(False));
        Result.AddPair('useSimulator', TJSONBool.Create(UseSim));
        Result.AddPair('host', Host);
        Result.AddPair('port', TJSONNumber.Create(Port));
        Result.AddPair('rawError', E.Message);
      end;
    end;
    FreeAndNil(Resp);
    FreeAndNil(Proto);
  finally
    FLock.Leave;
  end;
end;

end.
