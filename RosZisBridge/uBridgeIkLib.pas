unit uBridgeIkLib;

interface

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes,
  System.SyncObjs, System.JSON, uBridgeConfig;

type
  TBridgeIkLibController = class
  private
    FLock: TCriticalSection;
    FMsCorEeHandle: HMODULE;
    FClrReady: Boolean;
    FInitError: string;
    function EnsureClrBootstrapped: Boolean;
    function CallManagedJson(ReqObj: TJSONObject): TJSONObject;
  public
    constructor Create;
    destructor Destroy; override;

    function IsReady: Boolean;
    function GetStatusJson: TJSONObject;
    function SignPdfJson(ReqBody: TJSONObject): TJSONObject;
    function VerifyPdfJson(ReqBody: TJSONObject): TJSONObject;
    function CheckVarnostnaShemaJson(ReqBody: TJSONObject): TJSONObject;
  end;

var
  GIkLibBridge: TBridgeIkLibController = nil;

implementation

const
  CLSID_CLRMetaHost: TGUID = '{9280188D-0E8E-4867-B30C-7FA83884E8DE}';
  IID_ICLRMetaHost: TGUID = '{D332DB9E-B9B3-4125-8207-A14884F53216}';
  CLSID_CLRRuntimeHost: TGUID = '{90F1A06E-7712-4762-86B5-7A5EBA6BDB02}';
  IID_ICLRRuntimeInfo: TGUID = '{BD39D1D2-BA2F-486A-89B0-B4B0CB466891}';
  IID_ICLRRuntimeHost: TGUID = '{90F1A06C-7712-4762-86B5-7A5EBA6BDB02}';

type
  ICLRMetaHost = interface(IUnknown)
    ['{D332DB9E-B9B3-4125-8207-A14884F53216}']
    function GetRuntime(pwzVersion: LPCWSTR; const riid: TGUID; out ppRuntime: Pointer): HRESULT; stdcall;
    function GetVersionFromFile(pwzFilePath: LPCWSTR; pwzBuffer: LPWSTR; var pcchBuffer: DWORD): HRESULT; stdcall;
    function EnumerateInstalledRuntimes(out ppEnumerator: IUnknown): HRESULT; stdcall;
    function EnumerateLoadedRuntimes(hndProcess: THandle; out ppEnumerator: IUnknown): HRESULT; stdcall;
    function RequestRuntimeLoadedNotification(pCallbackFunction: Pointer): HRESULT; stdcall;
    function QueryLegacyV2RuntimeBinding(const riid: TGUID; out ppUnk: Pointer): HRESULT; stdcall;
    function ExitProcess(iExitCode: Integer): HRESULT; stdcall;
  end;

  ICLRRuntimeInfo = interface(IUnknown)
    ['{BD39D1D2-BA2F-486A-89B0-B4B0CB466891}']
    function GetVersionString(pwzBuffer: LPWSTR; var pcchBuffer: DWORD): HRESULT; stdcall;
    function GetRuntimeDirectory(pwzBuffer: LPWSTR; var pcchBuffer: DWORD): HRESULT; stdcall;
    function IsLoaded(hndProcess: THandle; out pbLoaded: BOOL): HRESULT; stdcall;
    function LoadErrorString(iResourceID: UINT; pwzBuffer: LPWSTR; var pcchBuffer: DWORD; iLocaleID: Integer): HRESULT; stdcall;
    function LoadLibrary(pwzDllName: LPCWSTR; out phndModule: HMODULE): HRESULT; stdcall;
    function GetProcAddress(pszProcName: LPCSTR; out ppProc: Pointer): HRESULT; stdcall;
    function GetInterface(const rclsid: TGUID; const riid: TGUID; out ppUnk: Pointer): HRESULT; stdcall;
    function IsLoadable(out pbLoadable: BOOL): HRESULT; stdcall;
    function SetDefaultStartupFlags(dwStartupFlags: DWORD; pwzHostConfigFile: LPCWSTR): HRESULT; stdcall;
    function GetDefaultStartupFlags(out pdwStartupFlags: DWORD; pwzHostConfigFile: LPWSTR; var pcchHostConfigFile: DWORD): HRESULT; stdcall;
    function BindAsLegacyV2Runtime: HRESULT; stdcall;
    function IsStarted(out pbStarted: BOOL; out pdwStartupFlags: DWORD): HRESULT; stdcall;
  end;

  ICLRRuntimeHost = interface(IUnknown)
    ['{90F1A06C-7712-4762-86B5-7A5EBA6BDB02}']
    function Start: HRESULT; stdcall;
    function Stop: HRESULT; stdcall;
    function SetHostControl(pHostControl: IUnknown): HRESULT; stdcall;
    function GetCLRControl(out pCLRControl: IUnknown): HRESULT; stdcall;
    function UnloadAppDomain(dwAppDomainId: DWORD; fWaitUntilDone: BOOL): HRESULT; stdcall;
    function ExecuteInAppDomain(dwAppDomainId: DWORD; pCallback: Pointer; cookie: Pointer): HRESULT; stdcall;
    function GetCurrentAppDomainId(out pdwAppDomainId: DWORD): HRESULT; stdcall;
    function ExecuteApplication(pwzAppFullName: LPCWSTR; dwManifestPaths: DWORD; ppwzManifestPaths: Pointer; dwActivationData: DWORD; ppwzActivationData: Pointer; out pReturnValue: Integer): HRESULT; stdcall;
    function ExecuteInDefaultAppDomain(pwzAssemblyPath: LPCWSTR; pwzTypeName: LPCWSTR; pwzMethodName: LPCWSTR; pwzArgument: LPCWSTR; out pReturnValue: DWORD): HRESULT; stdcall;
  end;

  TCLRCreateInstanceFn = function(const clsid: TGUID; const riid: TGUID; out ppInterface: Pointer): HRESULT; stdcall;
  TManagedInvokeJsonFn = function(jsonRequest: PWideChar): PWideChar; stdcall;

var
  GManagedInvokeFn: TManagedInvokeJsonFn = nil;
  GClrRuntimeHost: ICLRRuntimeHost = nil;

procedure ReceiveManagedInvokePtr(InvokeFnPtr: Pointer); stdcall;
begin
  @GManagedInvokeFn := InvokeFnPtr;
end;

{ TBridgeIkLibController }

constructor TBridgeIkLibController.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FMsCorEeHandle := 0;
  FClrReady := False;
  FInitError := '';
  EnsureClrBootstrapped;
end;

destructor TBridgeIkLibController.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TBridgeIkLibController.EnsureClrBootstrapped: Boolean;
var
  CLRCreateInstance: TCLRCreateInstanceFn;
  MetaPtr, InfoPtr, HostPtr: Pointer;
  MetaHost: ICLRMetaHost;
  RuntimeInfo: ICLRRuntimeInfo;
  Hr: HRESULT;
  Loadable: BOOL;
  RetVal: DWORD;
  AdapterPath, CbAddrStr: string;
begin
  FLock.Enter;
  try
    if FClrReady and Assigned(GManagedInvokeFn) then
      Exit(True);

    if GBridgeConfig <> nil then
      AdapterPath := GBridgeConfig.RosIkBridgeDllPath
    else
      AdapterPath := ExtractFilePath(ParamStr(0)) + 'RosIkBridge.dll';

    if not FileExists(AdapterPath) then
    begin
      FInitError := 'Manjka adapter RosIkBridge.dll na poti: ' + AdapterPath;
      Exit(False);
    end;

    if FMsCorEeHandle = 0 then
      FMsCorEeHandle := LoadLibrary('MSCorEE.dll');
    if FMsCorEeHandle = 0 then
    begin
      FInitError := 'MSCorEE.dll ni na voljo (.NET Framework 4.x ni namešèen).';
      Exit(False);
    end;

    @CLRCreateInstance := GetProcAddress(FMsCorEeHandle, 'CLRCreateInstance');
    if not Assigned(CLRCreateInstance) then
    begin
      FInitError := 'CLRCreateInstance ni bil najden v MSCorEE.dll.';
      Exit(False);
    end;

    MetaPtr := nil;
    Hr := CLRCreateInstance(CLSID_CLRMetaHost, IID_ICLRMetaHost, MetaPtr);
    if Failed(Hr) or (MetaPtr = nil) then
    begin
      FInitError := Format('CLRCreateInstance napaka: 0x%.8x', [Hr]);
      Exit(False);
    end;
    MetaHost := ICLRMetaHost(MetaPtr);
    MetaHost._Release;

    InfoPtr := nil;
    Hr := MetaHost.GetRuntime('v4.0.30319', IID_ICLRRuntimeInfo, InfoPtr);
    if Failed(Hr) or (InfoPtr = nil) then
    begin
      FInitError := Format('GetRuntime(v4.0.30319) napaka: 0x%.8x', [Hr]);
      Exit(False);
    end;
    RuntimeInfo := ICLRRuntimeInfo(InfoPtr);
    RuntimeInfo._Release;

    Loadable := False;
    if Failed(RuntimeInfo.IsLoadable(Loadable)) or (not Loadable) then
    begin
      FInitError := '.NET Runtime v4.0.30319 ni naložljiv v ta 32-bitni proces.';
      Exit(False);
    end;

    HostPtr := nil;
    Hr := RuntimeInfo.GetInterface(CLSID_CLRRuntimeHost, IID_ICLRRuntimeHost, HostPtr);
    if Failed(Hr) or (HostPtr = nil) then
    begin
      FInitError := Format('GetInterface(ICLRRuntimeHost) napaka: 0x%.8x', [Hr]);
      Exit(False);
    end;
    GClrRuntimeHost := ICLRRuntimeHost(HostPtr);
    GClrRuntimeHost._Release;

    Hr := GClrRuntimeHost.Start;
    if Failed(Hr) then
    begin
      FInitError := Format('ICLRRuntimeHost.Start napaka: 0x%.8x', [Hr]);
      Exit(False);
    end;

    CbAddrStr := IntToStr(NativeInt(@ReceiveManagedInvokePtr));
    RetVal := 99;
    Hr := GClrRuntimeHost.ExecuteInDefaultAppDomain(
      PWideChar(AdapterPath),
      'RosZis.IkBridgeEntry',
      'Bootstrap',
      PWideChar(CbAddrStr),
      RetVal
    );
    if Failed(Hr) or (RetVal <> 0) or (not Assigned(GManagedInvokeFn)) then
    begin
      FInitError := Format('Bootstrap RosIkBridge.dll ni uspel (HRESULT=0x%.8x, Ret=%d).', [Hr, RetVal]);
      Exit(False);
    end;

    FClrReady := True;
    FInitError := '';
    Result := True;
  finally
    FLock.Leave;
  end;
end;

function TBridgeIkLibController.IsReady: Boolean;
begin
  Result := EnsureClrBootstrapped;
end;

function TBridgeIkLibController.CallManagedJson(ReqObj: TJSONObject): TJSONObject;
var
  ReqStr, RespStr: string;
  RespPtr: PWideChar;
  Parsed: TJSONValue;
begin
  if not EnsureClrBootstrapped then
  begin
    Result := TJSONObject.Create;
    Result.AddPair('ok', TJSONBool.Create(False));
    Result.AddPair('error', FInitError);
    Exit;
  end;

  if (GBridgeConfig <> nil) then
  begin
    if ReqObj.GetValue('defaultCertPath') = nil then
      ReqObj.AddPair('defaultCertPath', GBridgeConfig.DefaultCertPath);
    if (ReqObj.GetValue('certPath') = nil) or (Trim(ReqObj.GetValue('certPath').Value) = '') then
    begin
      if ReqObj.GetValue('certPath') <> nil then
        ReqObj.RemovePair('certPath').Free;
      ReqObj.AddPair('certPath', GBridgeConfig.DefaultCertPath);
    end;
    if (ReqObj.GetValue('certPassword') = nil) then
      ReqObj.AddPair('certPassword', GBridgeConfig.DefaultCertPass);
    if (ReqObj.GetValue('okolje') = nil) then
      ReqObj.AddPair('okolje', GBridgeConfig.IkOkolje);
  end;

  ReqStr := ReqObj.ToJSON;
  RespPtr := GManagedInvokeFn(PWideChar(ReqStr));
  if RespPtr = nil then
  begin
    Result := TJSONObject.Create;
    Result.AddPair('ok', TJSONBool.Create(False));
    Result.AddPair('error', 'RosIkBridge.dll je vrnil prazen kazalec (nil).');
    Exit;
  end;

  try
    RespStr := WideCharToString(RespPtr);
  finally
    CoTaskMemFree(RespPtr);
  end;

  Parsed := TJSONObject.ParseJSONValue(RespStr);
  if Parsed is TJSONObject then
    Result := TJSONObject(Parsed)
  else
  begin
    FreeAndNil(Parsed);
    Result := TJSONObject.Create;
    Result.AddPair('ok', TJSONBool.Create(False));
    Result.AddPair('error', 'Neveljaven JSON odgovor iz RosIkBridge.dll');
    Result.AddPair('raw', RespStr);
  end;
end;

function TBridgeIkLibController.GetStatusJson: TJSONObject;
var
  Req: TJSONObject;
begin
  Req := TJSONObject.Create;
  try
    Req.AddPair('action', 'status');
    Result := CallManagedJson(Req);
  finally
    Req.Free;
  end;
end;

function TBridgeIkLibController.SignPdfJson(ReqBody: TJSONObject): TJSONObject;
var
  Req: TJSONObject;
begin
  if ReqBody <> nil then
    Req := TJSONObject(ReqBody.Clone)
  else
    Req := TJSONObject.Create;
  try
    if Req.GetValue('action') <> nil then
      Req.RemovePair('action').Free;
    Req.AddPair('action', 'sign-pdf');
    Result := CallManagedJson(Req);
  finally
    Req.Free;
  end;
end;

function TBridgeIkLibController.VerifyPdfJson(ReqBody: TJSONObject): TJSONObject;
var
  Req: TJSONObject;
begin
  if ReqBody <> nil then
    Req := TJSONObject(ReqBody.Clone)
  else
    Req := TJSONObject.Create;
  try
    if Req.GetValue('action') <> nil then
      Req.RemovePair('action').Free;
    Req.AddPair('action', 'verify-pdf');
    Result := CallManagedJson(Req);
  finally
    Req.Free;
  end;
end;

function TBridgeIkLibController.CheckVarnostnaShemaJson(ReqBody: TJSONObject): TJSONObject;
var
  Req: TJSONObject;
begin
  if ReqBody <> nil then
    Req := TJSONObject(ReqBody.Clone)
  else
    Req := TJSONObject.Create;
  try
    if Req.GetValue('action') <> nil then
      Req.RemovePair('action').Free;
    Req.AddPair('action', 'varnostna-shema-check');
    Result := CallManagedJson(Req);
  finally
    Req.Free;
  end;
end;

end.
