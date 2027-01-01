unit uBridgeHttpServer;

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.DateUtils,
  System.NetEncoding, System.Hash,
  IdHTTPServer, IdContext, IdCustomHTTPServer, IdSocketHandle, IdGlobal,
  uBridgeConfig, uBridgeIhis2, uBridgeIkLib, uBridgePosPayten, uBridgePosWorldline;

type
  TBridgeHttpServer = class
  private
    FHttp: TIdHTTPServer;
    procedure HandleCommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleCommandOther(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure ApplyPnaCorsHeaders(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    function ValidateBridgeToken(ARequestInfo: TIdHTTPRequestInfo; out ErrReason: string): Boolean;
    function DecodeBase64UrlToUtf8(const B64Url: string): string;
    function ReadJsonBody(ARequestInfo: TIdHTTPRequestInfo): TJSONObject;
    procedure WriteJsonResponse(AResponseInfo: TIdHTTPResponseInfo; StatusCode: Integer; JsonObj: TJSONObject; OwnsObj: Boolean = True);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
    class function GenerateDevToken(const Secret: string; TtlSec: Integer = 900): string;
  end;

var
  GHttpBridgeServer: TBridgeHttpServer = nil;

implementation

function GetReqHeader(ARequestInfo: TIdHTTPRequestInfo; const HeaderName: string): string;
begin
  Result := Trim(ARequestInfo.RawHeaders.Values[HeaderName]);
  if Result = '' then
    Result := Trim(ARequestInfo.CustomHeaders.Values[HeaderName]);
end;

{ TBridgeHttpServer }

constructor TBridgeHttpServer.Create;
begin
  inherited Create;
  FHttp := TIdHTTPServer.Create(nil);
  FHttp.ServerSoftware := 'RosZisBridge/1.0';
  FHttp.KeepAlive := False;
  FHttp.OnCommandGet := HandleCommandGet;
  FHttp.OnCommandOther := HandleCommandOther;
end;

destructor TBridgeHttpServer.Destroy;
begin
  Stop;
  FHttp.Free;
  inherited Destroy;
end;

procedure TBridgeHttpServer.Start;
var
  Binding: TIdSocketHandle;
  Port: Integer;
begin
  if FHttp.Active then
    Exit;
  Port := 17443;
  if GBridgeConfig <> nil then
    Port := GBridgeConfig.HttpPort;

  FHttp.Bindings.Clear;
  Binding := FHttp.Bindings.Add;
  Binding.IP := '127.0.0.1';
  Binding.Port := Port;
  FHttp.Active := True;
  BridgeLog('HTTP', Format('RosZisBridge HTTP strežnik posluša izkljuèno na http://127.0.0.1:%d', [Port]));
end;

procedure TBridgeHttpServer.Stop;
begin
  if FHttp.Active then
    FHttp.Active := False;
end;

function TBridgeHttpServer.IsActive: Boolean;
begin
  Result := FHttp.Active;
end;

class function TBridgeHttpServer.GenerateDevToken(const Secret: string; TtlSec: Integer): string;
var
  PayloadJson, PayloadB64, SigHex: string;
  ExpUnix: Int64;
  Bytes: TBytes;
begin
  ExpUnix := DateTimeToUnix(Now, False) + TtlSec;
  PayloadJson := Format('{"uid":1,"usr":"diag","exp":%d}', [ExpUnix]);
  Bytes := TEncoding.UTF8.GetBytes(PayloadJson);
  PayloadB64 := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  PayloadB64 := PayloadB64.Replace(#13, '').Replace(#10, '').Replace('+', '-').Replace('/', '_').TrimRight(['=']);
  SigHex := LowerCase(THashSHA2.GetHMAC(PayloadB64, Secret, SHA256));
  Result := PayloadB64 + '.' + SigHex;
end;

function TBridgeHttpServer.DecodeBase64UrlToUtf8(const B64Url: string): string;
var
  Padded: string;
  Bytes: TBytes;
begin
  Padded := B64Url.Replace('-', '+').Replace('_', '/');
  while (Length(Padded) mod 4) <> 0 do
    Padded := Padded + '=';
  Bytes := TNetEncoding.Base64.DecodeStringToBytes(Padded);
  Result := TEncoding.UTF8.GetString(Bytes);
end;

procedure TBridgeHttpServer.ApplyPnaCorsHeaders(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  OriginHdr, EchoOrigin: string;
begin
  OriginHdr := GetReqHeader(ARequestInfo, 'Origin');
  EchoOrigin := 'http://localhost:4100';
  if (OriginHdr <> '') and ((GBridgeConfig = nil) or GBridgeConfig.IsOriginAllowed(OriginHdr)) then
    EchoOrigin := OriginHdr;

  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Origin'] := EchoOrigin;
  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Private-Network'] := 'true';
  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Methods'] := 'GET, POST, OPTIONS';
  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Headers'] := 'Content-Type, X-Ros-Bridge-Token';
  AResponseInfo.CustomHeaders.Values['Access-Control-Max-Age'] := '600';
  AResponseInfo.CustomHeaders.Values['Vary'] := 'Origin';
end;

function ConstantTimeEqual(const A, B: string): Boolean;
var
  I, Diff: Integer;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  Diff := 0;
  for I := 1 to Length(A) do
    Diff := Diff or (Ord(A[I]) xor Ord(B[I]));
  Result := (Diff = 0);
end;

function TBridgeHttpServer.ValidateBridgeToken(ARequestInfo: TIdHTTPRequestInfo; out ErrReason: string): Boolean;
var
  RawToken, PayloadPart, SigPart, ExpectedSig, DecodedJson: string;
  DotPos: Integer;
  Val: TJSONValue;
  Obj: TJSONObject;
  ExpVal: Int64;
  NowUnix: Int64;
begin
  Result := False;
  RawToken := GetReqHeader(ARequestInfo, 'X-Ros-Bridge-Token');
  if RawToken = '' then
  begin
    ErrReason := 'Manjka obvezna varnostna glava X-Ros-Bridge-Token.';
    Exit(False);
  end;

  DotPos := Pos('.', RawToken);
  if DotPos <= 1 then
  begin
    ErrReason := 'Neveljavna oblika žetona X-Ros-Bridge-Token.';
    Exit(False);
  end;

  PayloadPart := Copy(RawToken, 1, DotPos - 1);
  SigPart := LowerCase(Copy(RawToken, DotPos + 1, MaxInt));
  ExpectedSig := LowerCase(THashSHA2.GetHMAC(PayloadPart, GBridgeConfig.SharedSecret, SHA256));

  if not ConstantTimeEqual(SigPart, ExpectedSig) then
  begin
    ErrReason := 'Neveljaven HMAC podpis žetona X-Ros-Bridge-Token.';
    Exit(False);
  end;

  try
    DecodedJson := DecodeBase64UrlToUtf8(PayloadPart);
    Val := TJSONObject.ParseJSONValue(DecodedJson);
    try
      if not (Val is TJSONObject) then
      begin
        ErrReason := 'Neveljavna JSON vsebina žetona.';
        Exit(False);
      end;
      Obj := TJSONObject(Val);
      if Obj.GetValue('exp') = nil then
      begin
        ErrReason := 'Žeton X-Ros-Bridge-Token nima obveznega polja exp.';
        Exit(False);
      end;
      ExpVal := StrToInt64Def(Obj.GetValue('exp').Value, 0);
      NowUnix := DateTimeToUnix(Now, False);
      if (ExpVal <= 0) or (ExpVal + 30 < NowUnix) then
      begin
        ErrReason := 'Žeton X-Ros-Bridge-Token je potekel ali neveljaven.';
        Exit(False);
      end;
    finally
      Val.Free;
    end;
  except
    on E: Exception do
    begin
      ErrReason := 'Napaka pri preverjanju žetona: ' + E.Message;
      Exit(False);
    end;
  end;

  ErrReason := '';
  Result := True;
end;

function TBridgeHttpServer.ReadJsonBody(ARequestInfo: TIdHTTPRequestInfo): TJSONObject;
var
  Bytes: TBytes;
  RawStr: string;
  Parsed: TJSONValue;
begin
  RawStr := '';
  if (ARequestInfo.PostStream <> nil) and (ARequestInfo.PostStream.Size > 0) then
  begin
    if ARequestInfo.PostStream.Size > (20 * 1024 * 1024) then
      raise Exception.Create('Zahtevek presega najveèjo dovoljeno velikost (20 MB).');
    ARequestInfo.PostStream.Position := 0;
    SetLength(Bytes, ARequestInfo.PostStream.Size);
    ARequestInfo.PostStream.ReadBuffer(Bytes[0], Length(Bytes));
    RawStr := TEncoding.UTF8.GetString(Bytes);
  end
  else if Trim(ARequestInfo.UnparsedParams) <> '' then
    RawStr := ARequestInfo.UnparsedParams;

  RawStr := Trim(RawStr);
  if RawStr = '' then
    Exit(TJSONObject.Create);

  Parsed := TJSONObject.ParseJSONValue(RawStr);
  if Parsed is TJSONObject then
    Result := TJSONObject(Parsed)
  else
  begin
    FreeAndNil(Parsed);
    Result := TJSONObject.Create;
  end;
end;

procedure TBridgeHttpServer.WriteJsonResponse(AResponseInfo: TIdHTTPResponseInfo; StatusCode: Integer; JsonObj: TJSONObject; OwnsObj: Boolean);
var
  JsonStr: string;
  Utf8Bytes: TBytes;
begin
  try
    if JsonObj <> nil then
      JsonStr := JsonObj.ToJSON
    else
      JsonStr := '{"ok":false}';

    Utf8Bytes := TEncoding.UTF8.GetBytes(JsonStr);
    AResponseInfo.ResponseNo := StatusCode;
    AResponseInfo.ContentType := 'application/json; charset=utf-8';
    AResponseInfo.ContentStream := TBytesStream.Create(Utf8Bytes);
    AResponseInfo.FreeContentStream := True;
  finally
    if OwnsObj then
      JsonObj.Free;
  end;
end;

procedure TBridgeHttpServer.HandleCommandOther(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  ApplyPnaCorsHeaders(ARequestInfo, AResponseInfo);
  if UpperCase(ARequestInfo.Command) = 'OPTIONS' then
  begin
    AResponseInfo.ResponseNo := 204;
    AResponseInfo.ContentText := '';
    Exit;
  end;
  HandleCommandGet(AContext, ARequestInfo, AResponseInfo);
end;

function JsonBool(Body: TJSONObject; const Key: string; DefVal: Boolean): Boolean;
var
  V: TJSONValue;
  S: string;
begin
  if Body = nil then
    Exit(DefVal);
  V := Body.GetValue(Key);
  if V = nil then
    Exit(DefVal);
  S := UpperCase(Trim(V.Value));
  if (S = '1') or (S = 'TRUE') or (S = 'DA') then
    Exit(True);
  if (S = '0') or (S = 'FALSE') or (S = 'NE') then
    Exit(False);
  Result := DefVal;
end;

function JsonStr(Body: TJSONObject; const Key, DefVal: string): string;
var
  V: TJSONValue;
begin
  if Body = nil then
    Exit(DefVal);
  V := Body.GetValue(Key);
  if V = nil then
    Exit(DefVal);
  Result := V.Value;
end;

function JsonInt(Body: TJSONObject; const Key: string; DefVal: Integer): Integer;
begin
  Result := StrToIntDef(Trim(JsonStr(Body, Key, IntToStr(DefVal))), DefVal);
end;

procedure TBridgeHttpServer.HandleCommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Method, Path, AuthErr, OriginHdr: string;
  Resp, Body, PosStatus: TJSONObject;
begin
  ApplyPnaCorsHeaders(ARequestInfo, AResponseInfo);
  Method := UpperCase(Trim(ARequestInfo.Command));
  Path := LowerCase(Trim(ARequestInfo.Document));

  if Method = 'OPTIONS' then
  begin
    AResponseInfo.ResponseNo := 204;
    Exit;
  end;

  OriginHdr := GetReqHeader(ARequestInfo, 'Origin');
  if (OriginHdr <> '') and (GBridgeConfig <> nil) and (not GBridgeConfig.IsOriginAllowed(OriginHdr)) then
  begin
    Resp := TJSONObject.Create;
    Resp.AddPair('ok', TJSONBool.Create(False));
    Resp.AddPair('error', 'Nedovoljen Origin: ' + OriginHdr);
    WriteJsonResponse(AResponseInfo, 403, Resp);
    Exit;
  end;

  if (Method = 'GET') and ((Path = '/health') or (Path = '/')) then
  begin
    Resp := TJSONObject.Create;
    Resp.AddPair('ok', TJSONBool.Create(True));
    Resp.AddPair('service', 'RosZisBridge');
    Resp.AddPair('version', '1.0.0');
    Resp.AddPair('arch', 'Win32-x86');
    Resp.AddPair('host', '127.0.0.1');
    Resp.AddPair('port', TJSONNumber.Create(GBridgeConfig.HttpPort));
    Resp.AddPair('tokenRequiredForApi', TJSONBool.Create(True));
    WriteJsonResponse(AResponseInfo, 200, Resp);
    Exit;
  end;

  if not ValidateBridgeToken(ARequestInfo, AuthErr) then
  begin
    BridgeLog('AUTH-401', Method + ' ' + Path + ' -> ' + AuthErr);
    Resp := TJSONObject.Create;
    Resp.AddPair('ok', TJSONBool.Create(False));
    Resp.AddPair('error', AuthErr);
    WriteJsonResponse(AResponseInfo, 401, Resp);
    Exit;
  end;

  BridgeLog('HTTP', Method + ' ' + Path);
  Body := nil;
  try
    if Method = 'POST' then
      Body := ReadJsonBody(ARequestInfo);

    if (Method = 'GET') and (Path = '/api/status') then
    begin
      Resp := TJSONObject.Create;
      Resp.AddPair('ok', TJSONBool.Create(True));
      Resp.AddPair('service', 'RosZisBridge');
      Resp.AddPair('ihis2', GIhis2Bridge.GetStatusJson);
      Resp.AddPair('iklib', GIkLibBridge.GetStatusJson);
      Resp.AddPair('payten', GPaytenBridge.GetStatusJson);
      Resp.AddPair('worldline', GWorldlineBridge.GetStatusJson);
      WriteJsonResponse(AResponseInfo, 200, Resp);
      Exit;
    end;

    if (Method = 'GET') and (Path = '/api/ihis/status') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIhis2Bridge.GetStatusJson);
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/ihis/verify-system') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIhis2Bridge.VerifySystemJson(JsonInt(Body, 'verifyType', 1)));
      Exit;
    end;
    if (Method = 'GET') and (Path = '/api/ihis/certificates') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIhis2Bridge.ListCertificatesJson);
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/ihis/sign-xml') then
    begin
      WriteJsonResponse(
        AResponseInfo,
        200,
        GIhis2Bridge.SignXmlJson(
          JsonStr(Body, 'xml', ''),
          JsonStr(Body, 'tagName', 'ONL'),
          JsonStr(Body, 'certificateName', 'Ros ZdravnikSpecialist'),
          JsonBool(Body, 'simulate', False)
        )
      );
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/ihis/login-pk') then
    begin
      WriteJsonResponse(
        AResponseInfo,
        200,
        GIhis2Bridge.LoginPkJson(
          JsonStr(Body, 'serverName', ''),
          JsonInt(Body, 'port', -1),
          JsonBool(Body, 'simulate', False)
        )
      );
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/ihis/logout-pk') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIhis2Bridge.LogoutPkJson(JsonBool(Body, 'simulate', False)));
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/ihis/read-kzz') then
    begin
      WriteJsonResponse(
        AResponseInfo,
        200,
        GIhis2Bridge.ReadKzzJson(
          JsonBool(Body, 'simulate', True),
          JsonStr(Body, 'zzzsStev', ''),
          JsonStr(Body, 'ime', ''),
          JsonStr(Body, 'priimek', '')
        )
      );
      Exit;
    end;

    if (Method = 'GET') and (Path = '/api/iklib/status') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIkLibBridge.GetStatusJson);
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/iklib/sign-pdf') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIkLibBridge.SignPdfJson(Body));
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/iklib/verify-pdf') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIkLibBridge.VerifyPdfJson(Body));
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/iklib/varnostna-shema/check') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GIkLibBridge.CheckVarnostnaShemaJson(Body));
      Exit;
    end;

    if (Method = 'GET') and (Path = '/api/pos/status') then
    begin
      PosStatus := TJSONObject.Create;
      PosStatus.AddPair('ok', TJSONBool.Create(True));
      PosStatus.AddPair('payten', GPaytenBridge.GetStatusJson);
      PosStatus.AddPair('worldline', GWorldlineBridge.GetStatusJson);
      WriteJsonResponse(AResponseInfo, 200, PosStatus);
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/pos/payten/transaction') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GPaytenBridge.ExecuteTransactionJson(Body));
      Exit;
    end;
    if (Method = 'POST') and (Path = '/api/pos/worldline/transaction') then
    begin
      WriteJsonResponse(AResponseInfo, 200, GWorldlineBridge.ExecuteTransactionJson(Body));
      Exit;
    end;

    Resp := TJSONObject.Create;
    Resp.AddPair('ok', TJSONBool.Create(False));
    Resp.AddPair('error', 'Neznana pot: ' + Method + ' ' + Path);
    WriteJsonResponse(AResponseInfo, 404, Resp);
  except
    on E: Exception do
    begin
      BridgeLog('HTTP-ERR', Method + ' ' + Path + ' -> ' + E.Message);
      Resp := TJSONObject.Create;
      Resp.AddPair('ok', TJSONBool.Create(False));
      Resp.AddPair('error', E.Message);
      WriteJsonResponse(AResponseInfo, 500, Resp);
    end;
  end;
  FreeAndNil(Body);
end;

end.
