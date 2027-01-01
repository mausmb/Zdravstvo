unit uBridgeIhis2;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs,
  System.JSON, System.Hash, System.NetEncoding, uBridgeConfig;

type
  TIhis2LoginFn = function(servername: PWideChar; port: Integer; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2LogoutFn = function(handle: DWORD; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2GetKzzFn = function(handle: DWORD; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2GetDataFn = function(handle: DWORD; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2SetDataFn = function(handle: DWORD; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2VerifySystemFn = function(verifyType: Integer; xmlData: PWideChar; var size: DWORD): DWORD; cdecl;
  TIhis2ListCertificatesFn = function(certificateList: PWideChar; var size: DWORD): DWORD; cdecl;
  // Po FrmMain.pas in UnitKarticaONL.FuncPodpisXML: SignXMLElement(WideString, var Integer, WideString, WideString) cdecl
  TIhis2SignXmlElementFn = function(xmlData: WideString; var size: Integer; tagName: WideString; certificateName: WideString): Integer; cdecl;

  TBridgeIhis2Controller = class
  private
    FLock: TCriticalSection;
    FDllHandle: HMODULE;
    FDllPath: string;
    FLoadError: string;
    FLoginHandle: DWORD;
    FSimulatedLogin: Boolean;

    FLogin: TIhis2LoginFn;
    FLogout: TIhis2LogoutFn;
    FGetKzz: TIhis2GetKzzFn;
    FGetData: TIhis2GetDataFn;
    FSetData: TIhis2SetDataFn;
    FVerifySystem: TIhis2VerifySystemFn;
    FListCertificates: TIhis2ListCertificatesFn;
    FSignXmlElement: TIhis2SignXmlElementFn;

    function EnsureLoaded: Boolean;
    function ExtractXmlTagText(const Xml, TagName: string): string;
    function BuildSimulatedSignedXml(const XmlInput, TagName, CertName: string): string;
  public
    constructor Create;
    destructor Destroy; override;

    function IsLoaded: Boolean;
    function GetStatusJson: TJSONObject;
    function VerifySystemJson(VerifyType: Integer): TJSONObject;
    function ListCertificatesJson: TJSONObject;
    function SignXmlJson(const XmlInput, TagName, CertName: string; Simulate: Boolean): TJSONObject;
    function LoginPkJson(const ServerName: string; Port: Integer; Simulate: Boolean): TJSONObject;
    function LogoutPkJson(Simulate: Boolean): TJSONObject;
    function ReadKzzJson(Simulate: Boolean; const SimZzzsStev, SimIme, SimPriimek: string): TJSONObject;
  end;

var
  GIhis2Bridge: TBridgeIhis2Controller = nil;

implementation

function SetDllDirectoryW(lpPathName: PWideChar): BOOL; stdcall; external kernel32;

{ TBridgeIhis2Controller }

constructor TBridgeIhis2Controller.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FDllHandle := 0;
  FLoginHandle := 0;
  FSimulatedLogin := False;
  EnsureLoaded;
end;

destructor TBridgeIhis2Controller.Destroy;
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

function TBridgeIhis2Controller.EnsureLoaded: Boolean;
var
  DllDir: string;
begin
  FLock.Enter;
  try
    if FDllHandle <> 0 then
      Exit(True);

    if GBridgeConfig <> nil then
      FDllPath := GBridgeConfig.Ihis2DllPath
    else
      FDllPath := ExtractFilePath(ParamStr(0)) + 'IHIS2.dll';

    if not FileExists(FDllPath) then
    begin
      FLoadError := 'Datoteka IHIS2.dll ne obstaja na poti: ' + FDllPath;
      Exit(False);
    end;

    DllDir := ExtractFileDir(FDllPath);
    if DllDir <> '' then
      SetDllDirectoryW(PWideChar(DllDir));

    FDllHandle := LoadLibraryW(PWideChar(FDllPath));
    if FDllHandle = 0 then
    begin
      FLoadError := SysErrorMessage(GetLastError);
      Exit(False);
    end;

    @FLogin := GetProcAddress(FDllHandle, 'Login');
    @FLogout := GetProcAddress(FDllHandle, 'Logout');
    @FGetKzz := GetProcAddress(FDllHandle, 'GetKZZ');
    @FGetData := GetProcAddress(FDllHandle, 'GetData');
    @FSetData := GetProcAddress(FDllHandle, 'SetData');
    @FVerifySystem := GetProcAddress(FDllHandle, 'VerifySystem');
    @FListCertificates := GetProcAddress(FDllHandle, 'ListCertificates');
    @FSignXmlElement := GetProcAddress(FDllHandle, 'SignXMLElement');

    FLoadError := '';
    Result := True;
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.IsLoaded: Boolean;
begin
  Result := EnsureLoaded;
end;

function TBridgeIhis2Controller.ExtractXmlTagText(const Xml, TagName: string): string;
var
  OpenTag, CloseTag: string;
  P1, P2: Integer;
begin
  Result := '';
  OpenTag := '<' + TagName + '>';
  CloseTag := '</' + TagName + '>';
  P1 := Pos(LowerCase(OpenTag), LowerCase(Xml));
  if P1 <= 0 then
  begin
    OpenTag := ':' + TagName + '>';
    P1 := Pos(LowerCase(OpenTag), LowerCase(Xml));
    if P1 > 0 then
      P1 := P1 + Length(OpenTag)
    else
      Exit('');
  end
  else
    P1 := P1 + Length(OpenTag);

  P2 := Pos(LowerCase(CloseTag), LowerCase(Copy(Xml, P1, MaxInt)));
  if P2 <= 0 then
  begin
    CloseTag := ':' + TagName + '>';
    P2 := Pos(LowerCase(CloseTag), LowerCase(Copy(Xml, P1, MaxInt)));
    if P2 > 0 then
    begin
      while (P2 > 1) and (Xml[P1 + P2 - 2] <> '<') do
        Dec(P2);
      Dec(P2);
    end;
  end;

  if P2 > 0 then
    Result := Trim(Copy(Xml, P1, P2 - 1));
end;

function TBridgeIhis2Controller.GetStatusJson: TJSONObject;
var
  Loaded: Boolean;
  BinDir: string;
  ExportsArr: TJSONArray;
begin
  Loaded := EnsureLoaded;
  Result := TJSONObject.Create;
  BinDir := ExtractFilePath(FDllPath);
  Result.AddPair('ok', TJSONBool.Create(Loaded));
  Result.AddPair('dllLoaded', TJSONBool.Create(Loaded));
  Result.AddPair('dllPath', FDllPath);
  Result.AddPair('hCardDllExists', TJSONBool.Create(FileExists(BinDir + 'HCardInterface.dll')));
  Result.AddPair('configXmlExists', TJSONBool.Create(FileExists(BinDir + 'IHIS2config.xml')));
  Result.AddPair('loggedIn', TJSONBool.Create((FLoginHandle <> 0) or FSimulatedLogin));
  Result.AddPair('simulatedSession', TJSONBool.Create(FSimulatedLogin));
  Result.AddPair('loginHandle', TJSONNumber.Create(FLoginHandle));
  if FLoadError <> '' then
    Result.AddPair('error', FLoadError);

  ExportsArr := TJSONArray.Create;
  if Assigned(FLogin) then ExportsArr.Add('Login');
  if Assigned(FLogout) then ExportsArr.Add('Logout');
  if Assigned(FGetKzz) then ExportsArr.Add('GetKZZ');
  if Assigned(FGetData) then ExportsArr.Add('GetData');
  if Assigned(FSetData) then ExportsArr.Add('SetData');
  if Assigned(FVerifySystem) then ExportsArr.Add('VerifySystem');
  if Assigned(FListCertificates) then ExportsArr.Add('ListCertificates');
  if Assigned(FSignXmlElement) then ExportsArr.Add('SignXMLElement');
  Result.AddPair('exports', ExportsArr);
end;

function TBridgeIhis2Controller.VerifySystemJson(VerifyType: Integer): TJSONObject;
var
  SizeNeeded: DWORD;
  Rc1, Rc2: DWORD;
  PBuf: PWideChar;
  XmlOut: string;
  EffType: Integer;
begin
  Result := TJSONObject.Create;
  FLock.Enter;
  try
    if not EnsureLoaded then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', FLoadError);
      Exit;
    end;
    if not Assigned(FVerifySystem) then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', 'Funkcija VerifySystem ni bila najdena v IHIS2.dll.');
      Exit;
    end;

    EffType := VerifyType;
    if EffType <= 0 then
      EffType := 1;

    SizeNeeded := 0;
    Rc1 := FVerifySystem(EffType, nil, SizeNeeded);
    XmlOut := '';
    Rc2 := Rc1;
    if SizeNeeded > 0 then
    begin
      PBuf := AllocMem((SizeNeeded + 4) * SizeOf(WideChar));
      try
        Rc2 := FVerifySystem(2, PBuf, SizeNeeded);
        XmlOut := WideCharToString(PBuf);
      finally
        FreeMem(PBuf);
      end;
    end;

    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('dllCalled', TJSONBool.Create(True));
    Result.AddPair('verifyType', TJSONNumber.Create(EffType));
    Result.AddPair('firstReturnCode', TJSONNumber.Create(Rc1));
    Result.AddPair('returnCode', TJSONNumber.Create(Rc2));
    Result.AddPair('bufferChars', TJSONNumber.Create(SizeNeeded));
    Result.AddPair('xml', XmlOut);
    Result.AddPair('opisNapake', ExtractXmlTagText(XmlOut, 'OpisNapake'));
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.ListCertificatesJson: TJSONObject;
var
  SizeNeeded: DWORD;
  Rc: DWORD;
  PBuf: PWideChar;
  RawList: string;
  Lines: TArray<string>;
  L: string;
  Arr: TJSONArray;
begin
  Result := TJSONObject.Create;
  FLock.Enter;
  try
    if not EnsureLoaded then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', FLoadError);
      Exit;
    end;
    if not Assigned(FListCertificates) then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', 'Funkcija ListCertificates ni bila najdena v IHIS2.dll.');
      Exit;
    end;

    SizeNeeded := 0;
    PBuf := nil;
    Rc := FListCertificates(PBuf, SizeNeeded);
    RawList := '';
    if SizeNeeded > 0 then
    begin
      PBuf := AllocMem((SizeNeeded + 4) * SizeOf(WideChar));
      try
        Rc := FListCertificates(PBuf, SizeNeeded);
        RawList := WideCharToString(PBuf);
      finally
        FreeMem(PBuf);
      end;
    end;

    Arr := TJSONArray.Create;
    Lines := RawList.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
    for L in Lines do
    begin
      if Trim(L) <> '' then
        Arr.Add(Trim(L));
    end;

    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('returnCode', TJSONNumber.Create(Rc));
    Result.AddPair('count', TJSONNumber.Create(Arr.Count));
    Result.AddPair('certificates', Arr);
    Result.AddPair('rawText', RawList);
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.BuildSimulatedSignedXml(const XmlInput, TagName, CertName: string): string;
var
  DigestB64, SigB64, SigBlock, CloseTag: string;
  HashBytes, SigBytes: TBytes;
  PClose: Integer;
begin
  HashBytes := THashSHA2.GetHashBytes(XmlInput, SHA256);
  DigestB64 := TNetEncoding.Base64.EncodeBytesToString(HashBytes);
  SigBytes := THashSHA2.GetHMACAsBytes(XmlInput + '|' + CertName, 'RosZisBridge_Sim_XmlDsig', SHA256);
  SigB64 := TNetEncoding.Base64.EncodeBytesToString(SigBytes);

  SigBlock :=
    '<Signature xmlns="http://www.w3.org/2000/09/xmldsig#">' +
      '<SignedInfo>' +
        '<CanonicalizationMethod Algorithm="http://www.w3.org/TR/2001/REC-xml-c14n-20010315"/>' +
        '<SignatureMethod Algorithm="http://www.w3.org/2001/04/xmldsig-more#rsa-sha256"/>' +
        '<Reference URI="#' + TagName + '">' +
          '<DigestMethod Algorithm="http://www.w3.org/2001/04/xmlenc#sha256"/>' +
          '<DigestValue>' + DigestB64 + '</DigestValue>' +
        '</Reference>' +
      '</SignedInfo>' +
      '<SignatureValue>' + SigB64 + '</SignatureValue>' +
      '<KeyInfo><KeyName>' + CertName + '</KeyName></KeyInfo>' +
    '</Signature>';

  CloseTag := '</' + TagName + '>';
  PClose := Pos(LowerCase(CloseTag), LowerCase(XmlInput));
  if PClose > 0 then
    Result := Copy(XmlInput, 1, PClose - 1) + SigBlock + Copy(XmlInput, PClose, MaxInt)
  else
    Result := XmlInput + sLineBreak + SigBlock;
end;

function TBridgeIhis2Controller.SignXmlJson(const XmlInput, TagName, CertName: string; Simulate: Boolean): TJSONObject;
var
  EffXml, EffTag, EffCert: string;
  WXml1, WXml2, WTag, WCert: WideString;
  SizeInt, Rc1, Rc2: Integer;
begin
  Result := TJSONObject.Create;
  EffTag := Trim(TagName);
  if EffTag = '' then
    EffTag := 'ONL';
  EffCert := Trim(CertName);
  if EffCert = '' then
    EffCert := 'Ros ZdravnikSpecialist';
  EffXml := Trim(XmlInput);
  if EffXml = '' then
    EffXml :=
      '<?xml version="1.0" encoding="UTF-8"?>' +
      '<ONL xmlns:onlC="http://zzzs.si/b2b/onl/0001/DataTypes/ONLComplexDataType">' +
        '<IzhodniPodatki><VsebinskiPodatki><Glava><onlC:Identifikator id="99"/></Glava></VsebinskiPodatki></IzhodniPodatki>' +
      '</ONL>';

  if Simulate then
  begin
    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('simulated', TJSONBool.Create(True));
    Result.AddPair('tagName', EffTag);
    Result.AddPair('certificateName', EffCert);
    Result.AddPair('signedXml', BuildSimulatedSignedXml(EffXml, EffTag, EffCert));
    Exit;
  end;

  FLock.Enter;
  try
    if not EnsureLoaded then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', FLoadError);
      Exit;
    end;
    if not Assigned(FSignXmlElement) then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', 'Funkcija SignXMLElement ni bila najdena v IHIS2.dll.');
      Exit;
    end;

    WXml1 := EffXml;
    WTag := EffTag;
    WCert := EffCert;
    SizeInt := 0;
    Rc1 := FSignXmlElement(WXml1, SizeInt, WTag, WCert);
    Rc2 := Rc1;
    WXml2 := '';
    if SizeInt > 0 then
    begin
      SetLength(WXml2, SizeInt);
      Rc2 := FSignXmlElement(WXml2, SizeInt, WTag, WCert);
    end;

    Result.AddPair('ok', TJSONBool.Create((Rc2 = 0) and (Trim(string(WXml2)) <> '')));
    Result.AddPair('simulated', TJSONBool.Create(False));
    Result.AddPair('firstReturnCode', TJSONNumber.Create(Rc1));
    Result.AddPair('returnCode', TJSONNumber.Create(Rc2));
    Result.AddPair('bufferChars', TJSONNumber.Create(SizeInt));
    Result.AddPair('tagName', EffTag);
    Result.AddPair('certificateName', EffCert);
    Result.AddPair('signedXml', Trim(string(WXml2)));
    if (Rc2 <> 0) or (Trim(string(WXml2)) = '') then
      Result.AddPair('hint', 'Certifikat "' + EffCert + '" morda ni namešèen v Windows Certificate Store ali PK kartica ni vstavljena. Za preizkus brez èitalca vklopite Simulate.');
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.LoginPkJson(const ServerName: string; Port: Integer; Simulate: Boolean): TJSONObject;
var
  EffServer: WideString;
  EffPort: Integer;
  SizeNeeded: DWORD;
  PBuf: PWideChar;
  XmlOut: string;
begin
  Result := TJSONObject.Create;
  if Simulate then
  begin
    FSimulatedLogin := True;
    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('simulated', TJSONBool.Create(True));
    Result.AddPair('loggedIn', TJSONBool.Create(True));
    Result.AddPair('loginHandle', TJSONNumber.Create(99001));
    Result.AddPair('message', 'Simulirana PK seja je aktivna (za delo brez fiziènega USB èitalca).');
    Exit;
  end;

  FLock.Enter;
  try
    if not EnsureLoaded then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', FLoadError);
      Exit;
    end;
    EffServer := ServerName;
    EffPort := Port;
    if EffPort = 0 then
      EffPort := -1;

    SizeNeeded := 0;
    FLoginHandle := FLogin(PWideChar(EffServer), EffPort, nil, SizeNeeded);
    XmlOut := '';
    if SizeNeeded > 0 then
    begin
      PBuf := AllocMem((SizeNeeded + 4) * SizeOf(WideChar));
      try
        FLoginHandle := FLogin(PWideChar(EffServer), EffPort, PBuf, SizeNeeded);
        XmlOut := WideCharToString(PBuf);
      finally
        FreeMem(PBuf);
      end;
    end;
    FSimulatedLogin := False;

    Result.AddPair('ok', TJSONBool.Create(FLoginHandle <> 0));
    Result.AddPair('simulated', TJSONBool.Create(False));
    Result.AddPair('loggedIn', TJSONBool.Create(FLoginHandle <> 0));
    Result.AddPair('loginHandle', TJSONNumber.Create(FLoginHandle));
    Result.AddPair('xml', XmlOut);
    Result.AddPair('opisNapake', ExtractXmlTagText(XmlOut, 'OpisNapake'));
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.LogoutPkJson(Simulate: Boolean): TJSONObject;
var
  SizeNeeded, Rc: DWORD;
  PBuf: PWideChar;
  XmlOut: string;
begin
  Result := TJSONObject.Create;
  if Simulate or FSimulatedLogin then
  begin
    FSimulatedLogin := False;
    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('simulated', TJSONBool.Create(True));
    Result.AddPair('loggedIn', TJSONBool.Create(False));
    Exit;
  end;

  FLock.Enter;
  try
    XmlOut := '';
    Rc := 0;
    if EnsureLoaded and Assigned(FLogout) and (FLoginHandle <> 0) then
    begin
      SizeNeeded := 0;
      Rc := FLogout(FLoginHandle, nil, SizeNeeded);
      if SizeNeeded > 0 then
      begin
        PBuf := AllocMem((SizeNeeded + 4) * SizeOf(WideChar));
        try
          Rc := FLogout(FLoginHandle, PBuf, SizeNeeded);
          XmlOut := WideCharToString(PBuf);
        finally
          FreeMem(PBuf);
        end;
      end;
      FLoginHandle := 0;
    end;
    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('returnCode', TJSONNumber.Create(Rc));
    Result.AddPair('loggedIn', TJSONBool.Create(False));
    Result.AddPair('xml', XmlOut);
  finally
    FLock.Leave;
  end;
end;

function TBridgeIhis2Controller.ReadKzzJson(Simulate: Boolean; const SimZzzsStev, SimIme, SimPriimek: string): TJSONObject;
var
  EffZzzs, EffIme, EffPriimek, SimXml, XmlOut: string;
  SizeNeeded, Rc: DWORD;
  PBuf: PWideChar;
begin
  Result := TJSONObject.Create;
  if Simulate then
  begin
    EffZzzs := Trim(SimZzzsStev);
    if EffZzzs = '' then
      EffZzzs := '045178605';
    EffIme := Trim(SimIme);
    if EffIme = '' then
      EffIme := 'JANEZ';
    EffPriimek := Trim(SimPriimek);
    if EffPriimek = '' then
      EffPriimek := 'VZOREC';

    SimXml :=
      '<?xml version="1.0" encoding="windows-1250"?>' +
      '<ONL>' +
        '<PodatkiKZZ>' +
          '<StevilkaZZZS>' + StringReplace(StringReplace(StringReplace(EffZzzs, '&', '&amp;', [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]) + '</StevilkaZZZS>' +
          '<Priimek>' + StringReplace(StringReplace(StringReplace(EffPriimek, '&', '&amp;', [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]) + '</Priimek>' +
          '<Ime>' + StringReplace(StringReplace(StringReplace(EffIme, '&', '&amp;', [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]) + '</Ime>' +
          '<DatumRojstva>1975-05-14</DatumRojstva>' +
          '<Spol>M</Spol>' +
          '<StatusOZZ>1</StatusOZZ>' +
          '<DatumOdOZZ>2020-01-01</DatumOdOZZ>' +
          '<DatumDoOZZ>2027-12-31</DatumDoOZZ>' +
        '</PodatkiKZZ>' +
      '</ONL>';

    Result.AddPair('ok', TJSONBool.Create(True));
    Result.AddPair('simulated', TJSONBool.Create(True));
    Result.AddPair('zzzsStev', EffZzzs);
    Result.AddPair('priimek', EffPriimek);
    Result.AddPair('ime', EffIme);
    Result.AddPair('datumRojstva', '14.05.1975');
    Result.AddPair('spol', 'M');
    Result.AddPair('statusOzz', 'UREJENO');
    Result.AddPair('xml', SimXml);
    Exit;
  end;

  FLock.Enter;
  try
    if not EnsureLoaded then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', FLoadError);
      Exit;
    end;
    if not Assigned(FGetKzz) then
    begin
      Result.AddPair('ok', TJSONBool.Create(False));
      Result.AddPair('error', 'Funkcija GetKZZ ni bila najdena v IHIS2.dll.');
      Exit;
    end;

    SizeNeeded := 0;
    Rc := FGetKzz(FLoginHandle, nil, SizeNeeded);
    XmlOut := '';
    if SizeNeeded > 0 then
    begin
      PBuf := AllocMem((SizeNeeded + 4) * SizeOf(WideChar));
      try
        Rc := FGetKzz(FLoginHandle, PBuf, SizeNeeded);
        XmlOut := WideCharToString(PBuf);
      finally
        FreeMem(PBuf);
      end;
    end;

    EffZzzs := ExtractXmlTagText(XmlOut, 'StevilkaZZZS');
    if EffZzzs = '' then
      EffZzzs := ExtractXmlTagText(XmlOut, 'ZZZSStev');

    Result.AddPair('ok', TJSONBool.Create((Rc = 0) and (EffZzzs <> '')));
    Result.AddPair('simulated', TJSONBool.Create(False));
    Result.AddPair('returnCode', TJSONNumber.Create(Rc));
    Result.AddPair('zzzsStev', EffZzzs);
    Result.AddPair('priimek', ExtractXmlTagText(XmlOut, 'Priimek'));
    Result.AddPair('ime', ExtractXmlTagText(XmlOut, 'Ime'));
    Result.AddPair('xml', XmlOut);
    Result.AddPair('opisNapake', ExtractXmlTagText(XmlOut, 'OpisNapake'));
  finally
    FLock.Leave;
  end;
end;

end.
