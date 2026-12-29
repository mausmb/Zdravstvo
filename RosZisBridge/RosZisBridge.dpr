program RosZisBridge;

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  uBridgeConfig in 'uBridgeConfig.pas',
  uBridgeIhis2 in 'uBridgeIhis2.pas',
  uBridgeIkLib in 'uBridgeIkLib.pas',
  uEcrConsts in 'pos_payten\uEcrConsts.pas',
  uEcrTransport in 'pos_payten\uEcrTransport.pas',
  uEmvUtils in 'pos_payten\uEmvUtils.pas',
  uEcrProtocol in 'pos_payten\uEcrProtocol.pas',
  uEcrMockServer in 'uEcrMockServer.pas',
  uBridgePosPayten in 'uBridgePosPayten.pas',
  TimApi in 'pos_worldline\TimApi.pas',
  TimLogic in 'pos_worldline\TimLogic.pas',
  uBridgePosWorldline in 'uBridgePosWorldline.pas',
  uBridgeHttpServer in 'uBridgeHttpServer.pas',
  uFrmBridgeDiag in 'uFrmBridgeDiag.pas' {frmBridgeDiag}
  {$IFDEF AUTOPILOT}
  , Autopilot.Bridge.Core,
  Autopilot.Bridge.NamedPipe,
  Autopilot.Bridge.NativeDialogs,
  Autopilot.Bridge.Commands,
  Autopilot.Bridge.Vcl
  {$ENDIF};

var
  GMutex: THandle;

begin
  GMutex := CreateMutex(nil, True, 'Local\ROS_ZIS_BRIDGE_SINGLETON_17443');
  if (GMutex <> 0) and (GetLastError = ERROR_ALREADY_EXISTS) then
  begin
    CloseHandle(GMutex);
    Exit;
  end;

  GBridgeConfig := TBridgeConfig.Create;
  GIhis2Bridge := TBridgeIhis2Controller.Create;
  GIkLibBridge := TBridgeIkLibController.Create;
  GPaytenBridge := TBridgePosPaytenController.Create;
  GWorldlineBridge := TBridgePosWorldlineController.Create;
  GHttpBridgeServer := TBridgeHttpServer.Create;
  try
    GHttpBridgeServer.Start;

    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.Title := 'ROS ZIS Bridge';
    if FindCmdLineSwitch('minimized', ['-', '/'], True) or FindCmdLineSwitch('tray', ['-', '/'], True) then
      Application.ShowMainForm := False;

    Application.CreateForm(TfrmBridgeDiag, frmBridgeDiag);
    {$IFDEF AUTOPILOT}
    Autopilot.Bridge.Vcl.StartBridge;
    {$ENDIF}
    Application.Run;
  finally
    FreeAndNil(GHttpBridgeServer);
    FreeAndNil(GWorldlineBridge);
    FreeAndNil(GPaytenBridge);
    FreeAndNil(GIkLibBridge);
    FreeAndNil(GIhis2Bridge);
    if GMutex <> 0 then
      CloseHandle(GMutex);
  end;
end.
