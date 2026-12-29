object frmBridgeDiag: TfrmBridgeDiag
  Left = 0
  Top = 0
  Caption = 'ROS ZIS Bridge - Lokalni diagnostik (IHIS2 / IKLib / POS TCP)'
  ClientHeight = 520
  ClientWidth = 860
  Color = clBtnFace
  Font.Charset = EASTEUROPE_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCloseQuery = FormCloseQuery
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 860
    Height = 54
    Align = alTop
    BevelOuter = bvNone
    Color = 2366735
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 14
      Top = 8
      Width = 420
      Height = 17
      Caption = 'ROS ZIS Bridge (Win32 x86) - ZZZS IHIS2 + NIJZ IKLib + POS TCP/IP'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = clWhite
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblHttpEndpoint: TLabel
      Left = 14
      Top = 29
      Width = 360
      Height = 15
      Caption = 'HTTP: http://127.0.0.1:17443'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = 14540253
      Font.Height = -12
      Font.Name = 'Consolas'
      Font.Style = []
      ParentFont = False
    end
  end
  object pnlToolbar: TPanel
    Left = 0
    Top = 54
    Width = 860
    Height = 42
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object btnRefreshStatus: TButton
      Left = 10
      Top = 7
      Width = 108
      Height = 28
      Caption = 'Osvezi statuse'
      TabOrder = 0
      OnClick = btnRefreshStatusClick
    end
    object btnTestIhis: TButton
      Left = 124
      Top = 7
      Width = 120
      Height = 28
      Caption = 'Test IHIS2 Verify'
      TabOrder = 1
      OnClick = btnTestIhisClick
    end
    object btnTestIkLibPdf: TButton
      Left = 250
      Top = 7
      Width = 146
      Height = 28
      Caption = 'Test IKLib PDF+Geslo'
      TabOrder = 2
      OnClick = btnTestIkLibPdfClick
    end
    object btnTestPaytenSim: TButton
      Left = 402
      Top = 7
      Width = 136
      Height = 28
      Caption = 'Test Payten TCP Sim'
      TabOrder = 3
      OnClick = btnTestPaytenSimClick
    end
    object btnTestWorldline: TButton
      Left = 544
      Top = 7
      Width = 136
      Height = 28
      Caption = 'Test Worldline TIM'
      TabOrder = 4
      OnClick = btnTestWorldlineClick
    end
    object btnClearLog: TButton
      Left = 686
      Top = 7
      Width = 82
      Height = 28
      Caption = 'Pocisti log'
      TabOrder = 5
      OnClick = btnClearLogClick
    end
    object btnExitApp: TButton
      Left = 774
      Top = 7
      Width = 76
      Height = 28
      Caption = 'Izhod'
      TabOrder = 6
      OnClick = btnExitAppClick
    end
  end
  object pnlStatusGrid: TPanel
    Left = 0
    Top = 96
    Width = 860
    Height = 56
    Align = alTop
    BevelOuter = bvLowered
    TabOrder = 2
    object lblIhisStatus: TLabel
      Left = 14
      Top = 8
      Width = 390
      Height = 15
      Caption = '1. IHIS2.dll: ...'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblIkLibStatus: TLabel
      Left = 430
      Top = 8
      Width = 410
      Height = 15
      Caption = '2. IKLib.dll: ...'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblPaytenStatus: TLabel
      Left = 14
      Top = 30
      Width = 390
      Height = 15
      Caption = '3. Payten ECR250a: ...'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblWorldlineStatus: TLabel
      Left = 430
      Top = 30
      Width = 410
      Height = 15
      Caption = '4. Worldline timapi.dll: ...'
      Font.Charset = EASTEUROPE_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
  end
  object memLog: TMemo
    Left = 0
    Top = 152
    Width = 860
    Height = 368
    Align = alClient
    Font.Charset = EASTEUROPE_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 3
    WordWrap = False
  end
  object trayIcon: TTrayIcon
    PopupMenu = pmTray
    OnDblClick = trayIconDblClick
    Left = 760
    Top = 180
  end
  object pmTray: TPopupMenu
    Left = 808
    Top = 180
    object mniShowDiag: TMenuItem
      Caption = 'Odpri diagnosticno okno'
      Default = True
      OnClick = mniShowDiagClick
    end
    object mniExitBridge: TMenuItem
      Caption = 'Izhod iz RosZisBridge'
      OnClick = mniExitBridgeClick
    end
  end
end
