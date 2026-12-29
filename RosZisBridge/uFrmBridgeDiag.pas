unit uFrmBridgeDiag;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  System.JSON, System.NetEncoding,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Menus,
  uBridgeConfig, uBridgeIhis2, uBridgeIkLib, uBridgePosPayten,
  uBridgePosWorldline, uBridgeHttpServer;

type
  TfrmBridgeDiag = class(TForm)
    pnlTop: TPanel;
    lblTitle: TLabel;
    lblHttpEndpoint: TLabel;
    pnlStatusGrid: TPanel;
    lblIhisStatus: TLabel;
    lblIkLibStatus: TLabel;
    lblPaytenStatus: TLabel;
    lblWorldlineStatus: TLabel;
    pnlToolbar: TPanel;
    btnRefreshStatus: TButton;
    btnTestIhis: TButton;
    btnTestIkLibPdf: TButton;
    btnTestPaytenSim: TButton;
    btnTestWorldline: TButton;
    btnClearLog: TButton;
    btnExitApp: TButton;
    memLog: TMemo;
    trayIcon: TTrayIcon;
    pmTray: TPopupMenu;
    mniShowDiag: TMenuItem;
    mniExitBridge: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnRefreshStatusClick(Sender: TObject);
    procedure btnTestIhisClick(Sender: TObject);
    procedure btnTestIkLibPdfClick(Sender: TObject);
    procedure btnTestPaytenSimClick(Sender: TObject);
    procedure btnTestWorldlineClick(Sender: TObject);
    procedure btnClearLogClick(Sender: TObject);
    procedure btnExitAppClick(Sender: TObject);
    procedure mniShowDiagClick(Sender: TObject);
    procedure mniExitBridgeClick(Sender: TObject);
    procedure trayIconDblClick(Sender: TObject);
  private
    FAllowExit: Boolean;
    procedure OnBridgeLog(const Category, Msg: string);
    procedure AppendLogLine(const TextLine: string);
    function BuildMinimalPdfBase64: string;
  public
    procedure RefreshModuleStatuses;
  end;

var
  frmBridgeDiag: TfrmBridgeDiag;

implementation

{$R *.dfm}

procedure TfrmBridgeDiag.FormCreate(Sender: TObject);
begin
  FAllowExit := False;
  GBridgeLogCallback := OnBridgeLog;

  lblHttpEndpoint.Caption := Format('HTTP: http://127.0.0.1:%d | Payten Sim: 127.0.0.1:%d', [
    GBridgeConfig.HttpPort,
    GBridgeConfig.PaytenSimPort
  ]);

  trayIcon.Hint := Format('ROS ZIS Bridge (127.0.0.1:%d)', [GBridgeConfig.HttpPort]);
  trayIcon.Visible := True;

  RefreshModuleStatuses;
  BridgeLog('BOOT', 'RosZisBridge.exe diagnostièno okno pripravljeno.');
end;

procedure TfrmBridgeDiag.FormDestroy(Sender: TObject);
begin
  GBridgeLogCallback := nil;
  trayIcon.Visible := False;
end;

procedure TfrmBridgeDiag.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if (not FAllowExit) and FindCmdLineSwitch('tray', ['-', '/'], True) then
  begin
    CanClose := False;
    Hide;
  end
  else
    CanClose := True;
end;

procedure TfrmBridgeDiag.AppendLogLine(const TextLine: string);
begin
  if csDestroying in ComponentState then
    Exit;
  if memLog.Lines.Count > 500 then
    memLog.Lines.Delete(0);
  memLog.Lines.Add(TextLine);
end;

procedure TfrmBridgeDiag.OnBridgeLog(const Category, Msg: string);
var
  Line: string;
begin
  Line := FormatDateTime('hh:nn:ss', Now) + ' [' + Category + '] ' + Msg;
  if GetCurrentThreadId = MainThreadID then
    AppendLogLine(Line)
  else
    TThread.Queue(nil,
      procedure
      begin
        if Assigned(frmBridgeDiag) then
          frmBridgeDiag.AppendLogLine(Line);
      end
    );
end;

procedure TfrmBridgeDiag.RefreshModuleStatuses;
var
  IkJson: TJSONObject;
  IkVer: string;
begin
  if GIhis2Bridge.IsLoaded then
    lblIhisStatus.Caption := '1. IHIS2.dll: NALOŽEN (OK)'
  else
    lblIhisStatus.Caption := '1. IHIS2.dll: MANJKA / NAPAKA';

  IkVer := '';
  if GIkLibBridge.IsReady then
  begin
    IkJson := GIkLibBridge.GetStatusJson;
    try
      if IkJson.GetValue('ikLibVersion') <> nil then
        IkVer := IkJson.GetValue('ikLibVersion').Value;
    finally
      IkJson.Free;
    end;
    lblIkLibStatus.Caption := '2. IKLib.dll (CLR in-proc): OK v' + IkVer;
  end
  else
    lblIkLibStatus.Caption := '2. IKLib.dll (CLR in-proc): NAPAKA';

  if GPaytenBridge.IsSimulatorActive then
    lblPaytenStatus.Caption := Format('3. Payten ECR250a: TCP SIM :%d AKTIVEN', [GBridgeConfig.PaytenSimPort])
  else
    lblPaytenStatus.Caption := '3. Payten ECR250a: SIM USTAVLJEN';

  if GWorldlineBridge.IsDllReady then
    lblWorldlineStatus.Caption := '4. Worldline timapi.dll: C-API VERIFICIRAN (OK)'
  else
    lblWorldlineStatus.Caption := '4. Worldline timapi.dll: NI NALOŽEN';
end;

procedure TfrmBridgeDiag.btnRefreshStatusClick(Sender: TObject);
begin
  RefreshModuleStatuses;
  BridgeLog('DIAG', 'Statusi vseh 4 modulov osveženi.');
end;

procedure TfrmBridgeDiag.btnTestIhisClick(Sender: TObject);
var
  Res: TJSONObject;
begin
  Res := GIhis2Bridge.VerifySystemJson(1);
  try
    BridgeLog('TEST-IHIS2', Res.ToJSON);
  finally
    Res.Free;
  end;
end;

function TfrmBridgeDiag.BuildMinimalPdfBase64: string;
const
  MinimalPdf =
    '%PDF-1.4'#10 +
    '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj'#10 +
    '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj'#10 +
    '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj'#10 +
    '4 0 obj<</Length 58>>stream'#10 +
    'BT /F1 14 Tf 50 780 Td (ROS Web ZIS Testni Izvid) Tj ET'#10 +
    'endstream'#10'endobj'#10 +
    '5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj'#10 +
    'xref'#10'0 6'#10 +
    '0000000000 65535 f '#10 +
    '0000000009 00000 n '#10 +
    '0000000052 00000 n '#10 +
    '0000000101 00000 n '#10 +
    '0000000206 00000 n '#10 +
    '0000000313 00000 n '#10 +
    'trailer<</Size 6/Root 1 0 R>>'#10 +
    'startxref'#10'381'#10'%%EOF';
var
  B: TBytes;
begin
  B := TEncoding.ASCII.GetBytes(MinimalPdf);
  Result := TNetEncoding.Base64.EncodeBytesToString(B).Replace(#13, '').Replace(#10, '');
end;

procedure TfrmBridgeDiag.btnTestIkLibPdfClick(Sender: TObject);
var
  Req, Res: TJSONObject;
begin
  Req := TJSONObject.Create;
  try
    Req.AddPair('mode', 'sign_and_encrypt');
    Req.AddPair('userPassword', '045178605');
    Req.AddPair('reason', 'Self-Test PAdES + Geslo');
    Req.AddPair('pdfBase64', BuildMinimalPdfBase64);
    Res := GIkLibBridge.SignPdfJson(Req);
    try
      if Res.GetValue('pdfBase64') <> nil then
        Res.RemovePair('pdfBase64').Free;
      BridgeLog('TEST-IKLIB', Res.ToJSON);
    finally
      Res.Free;
    end;
  finally
    Req.Free;
  end;
end;

procedure TfrmBridgeDiag.btnTestPaytenSimClick(Sender: TObject);
var
  Req, Res: TJSONObject;
begin
  Req := TJSONObject.Create;
  try
    Req.AddPair('useSimulator', TJSONBool.Create(True));
    Req.AddPair('transType', '1');
    Req.AddPair('amount', '25.50');
    Req.AddPair('reference', '000123');
    Res := GPaytenBridge.ExecuteTransactionJson(Req);
    try
      BridgeLog('TEST-PAYTEN', Res.ToJSON);
    finally
      Res.Free;
    end;
  finally
    Req.Free;
  end;
end;

procedure TfrmBridgeDiag.btnTestWorldlineClick(Sender: TObject);
var
  Req, Res: TJSONObject;
begin
  Req := TJSONObject.Create;
  try
    Req.AddPair('useSimulator', TJSONBool.Create(True));
    Req.AddPair('action', 'purchase');
    Req.AddPair('amount', '42.00');
    Req.AddPair('invoiceNum', 'ZIS-TEST-01');
    Res := GWorldlineBridge.ExecuteTransactionJson(Req);
    try
      BridgeLog('TEST-WORLDLINE', Res.ToJSON);
    finally
      Res.Free;
    end;
  finally
    Req.Free;
  end;
end;

procedure TfrmBridgeDiag.btnClearLogClick(Sender: TObject);
begin
  memLog.Lines.Clear;
end;

procedure TfrmBridgeDiag.btnExitAppClick(Sender: TObject);
begin
  FAllowExit := True;
  Close;
end;

procedure TfrmBridgeDiag.mniShowDiagClick(Sender: TObject);
begin
  Show;
  WindowState := wsNormal;
  BringToFront;
end;

procedure TfrmBridgeDiag.mniExitBridgeClick(Sender: TObject);
begin
  FAllowExit := True;
  Close;
end;

procedure TfrmBridgeDiag.trayIconDblClick(Sender: TObject);
begin
  mniShowDiagClick(Sender);
end;

end.
