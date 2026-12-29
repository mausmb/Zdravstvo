unit uEcrMockServer;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs,
  IdTCPServer, IdContext, IdGlobal, IdSocketHandle,
  uEcrConsts;

type
  TEcrMockServer = class
  private
    FServer: TIdTCPServer;
    FPort: Integer;
    FLock: TCriticalSection;
    FTxCounter: Integer;
    FLastRrn: string;
    procedure OnExecute(AContext: TIdContext);
    function BuildFrame(const Payload: AnsiString): TIdBytes;
    function WaitClientAck(AContext: TIdContext; TimeoutMs: Integer): Boolean;
    function BuildMessage10Payload(
      const TermId, SrcId, SeqNum, TransType, TransNum, AmountCents, CurrencyStr: AnsiString;
      out OutRrn, OutAuth: string
    ): AnsiString;
  public
    constructor Create(APort: Integer);
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
    property Port: Integer read FPort;
    property TxCounter: Integer read FTxCounter;
    property LastRrn: string read FLastRrn;
  end;

implementation

uses
  uBridgeConfig;

{ TEcrMockServer }

constructor TEcrMockServer.Create(APort: Integer);
begin
  inherited Create;
  FPort := APort;
  FLock := TCriticalSection.Create;
  FTxCounter := 1000;
  FLastRrn := '';
  FServer := TIdTCPServer.Create(nil);
  FServer.OnExecute := OnExecute;
end;

destructor TEcrMockServer.Destroy;
begin
  Stop;
  FServer.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TEcrMockServer.Start;
var
  Binding: TIdSocketHandle;
begin
  if FServer.Active then
    Exit;
  FServer.Bindings.Clear;
  Binding := FServer.Bindings.Add;
  Binding.IP := '127.0.0.1';
  Binding.Port := FPort;
  FServer.Active := True;
  BridgeLog('PAYTEN-SIM', Format('Vgrajen TCP ECR250a simulator posluša na 127.0.0.1:%d', [FPort]));
end;

procedure TEcrMockServer.Stop;
begin
  if FServer.Active then
    FServer.Active := False;
end;

function TEcrMockServer.IsActive: Boolean;
begin
  Result := FServer.Active;
end;

function TEcrMockServer.BuildFrame(const Payload: AnsiString): TIdBytes;
var
  I: Integer;
  Lrc: Byte;
begin
  SetLength(Result, Length(Payload) + 3);
  Result[0] := Ord(STX);
  Lrc := 0;
  for I := 1 to Length(Payload) do
  begin
    Result[I] := Ord(Payload[I]);
    Lrc := Lrc xor Ord(Payload[I]);
  end;
  Result[Length(Payload) + 1] := Ord(ETX);
  Lrc := Lrc xor Ord(ETX);
  Result[Length(Payload) + 2] := Lrc;
end;

function TEcrMockServer.WaitClientAck(AContext: TIdContext; TimeoutMs: Integer): Boolean;
var
  B: Byte;
begin
  Result := False;
  AContext.Connection.IOHandler.ReadTimeout := TimeoutMs;
  try
    B := AContext.Connection.IOHandler.ReadByte;
    Result := (B = Ord(ACK));
  except
    Result := False;
  end;
end;

function LeftPadAnsi(const S: AnsiString; Len: Integer; Ch: AnsiChar): AnsiString;
begin
  Result := S;
  while Length(Result) < Len do
    Result := Ch + Result;
end;

function TEcrMockServer.BuildMessage10Payload(
  const TermId, SrcId, SeqNum, TransType, TransNum, AmountCents, CurrencyStr: AnsiString;
  out OutRrn, OutAuth: string
): AnsiString;
var
  Parts: array[0..80] of AnsiString;
  I, NextTx: Integer;
  TxNum6, DateStr, TimeStr, EffAmt, EffCur, ActionTitle, SlipText: AnsiString;
  AmtFloat: Currency;
begin
  FLock.Enter;
  try
    Inc(FTxCounter);
    NextTx := FTxCounter;
    OutRrn := FormatDateTime('yymmdd', Now) + Format('%.6d', [NextTx mod 1000000]);
    FLastRrn := OutRrn;
    OutAuth := Format('A%.5d', [NextTx mod 100000]);
  finally
    FLock.Leave;
  end;

  for I := Low(Parts) to High(Parts) do
    Parts[I] := '';

  TxNum6 := LeftPadAnsi(TransNum, 6, '0');
  if (TxNum6 = '000000') or (Trim(string(TransNum)) = '') then
    TxNum6 := AnsiString(Format('%.6d', [NextTx mod 1000000]));

  DateStr := AnsiString(FormatDateTime('ddmmyy', Now));
  TimeStr := AnsiString(FormatDateTime('hhnnss', Now));
  EffAmt := AmountCents;
  if EffAmt = '' then
    EffAmt := '0';
  EffCur := CurrencyStr;
  if EffCur = '' then
    EffCur := '978';

  AmtFloat := StrToInt64Def(string(EffAmt), 0) / 100.0;
  if TransType = '10' then
    ActionTitle := 'STORNO (VOID)'
  else if TransType = '05' then
    ActionTitle := 'DOBROPIS (REFUND)'
  else if TransType = '30' then
    ActionTitle := 'ZAKLJUCEK DNEVA'
  else if TransType = '00' then
    ActionTitle := 'INIT TERMINALA'
  else
    ActionTitle := 'NAKUP (SALE)';

  // Indeksi Parts[0..80] se 1:1 ujemajo s TEcrProtocol.ParseMessage10 v uEcrProtocol.pas!
  Parts[0] :=
    '10' +
    LeftPadAnsi(TermId, 2, '0') +
    LeftPadAnsi(SrcId, 2, '0') +
    LeftPadAnsi(SeqNum, 4, '0') +
    LeftPadAnsi(TransType, 2, '0') +
    '01' + // TransactionFlag '01' = APPROVED
    Copy(TxNum6, 1, 6) +
    '0001' + // BatchNumber
    DateStr +
    TimeStr;

  Parts[1] := EffAmt; // TransactionAmount1
  Parts[3] := '+2'; // AmountExponent
  Parts[4] := EffCur; // AmountCurrency
  Parts[5] := 'C'; // Contactless / Chip
  Parts[6] := '5413330089104242'; // CardNumber (MaskPAN ga maskira v ************4242)
  Parts[7] := '1229'; // ExpirationDate
  Parts[10] := AnsiString(OutAuth); // AuthorizationCode
  Parts[11] := 'TID18250'; // TIDNumber
  Parts[12] := 'MID0099881'; // MIDNumber
  Parts[13] := 'MASTERCARD'; // CompanyName
  Parts[20] := 'ODOBRENO'; // DisplayMessage
  Parts[23] := '8407A00000000410109F120A4D415354455243415244950500000080009F26081122334455667788'; // EMV TLV
  Parts[24] := '0'; // SignatureLinePrintFlag
  Parts[25] := 'PAYTEN SIM SLO'; // AcquirerName
  Parts[32] := '000'; // FullResponseCode
  Parts[37] := 'TESTNI IMETNIK'; // CardholderName
  Parts[38] := AnsiString(OutRrn); // RRN
  Parts[40] := '0'; // Tip

  SlipText :=
    '=== PAYTEN ECR250a TCP/IP SLIP ===' + #10 +
    'TID: TID18250   MID: MID0099881' + #10 +
    'VRSTA: ' + ActionTitle + #10 +
    'KARTICA: MASTERCARD ************4242' + #10 +
    'ZNESEK: ' + AnsiString(FormatFloat('0.00', AmtFloat)) + ' EUR' + #10 +
    'AVTORIZACIJA: ' + AnsiString(OutAuth) + '  RRN: ' + AnsiString(OutRrn) + #10 +
    'ST. TRANSAKCIJE: ' + Copy(TxNum6, 1, 6) + #10 +
    'STATUS: 01 ODOBRENO (LOOPBACK SIM)' + #10 +
    '==================================';
  Parts[45] := SlipText; // FormattedTextToPrint

  Result := Parts[0];
  for I := 1 to 68 do
    Result := Result + FS + Parts[I];
end;

procedure TEcrMockServer.OnExecute(AContext: TIdContext);
var
  B, RecvLrc, CalcLrc: Byte;
  Buf: TBytes;
  I: Integer;
  Payload, HoldPayload, FinalPayload: AnsiString;
  TermId, SrcId, SeqNum, TransType, TransNum, AmountStr, CurStr: AnsiString;
  Parts: TArray<string>;
  AckBytes: TIdBytes;
  OutRrn, OutAuth: string;
begin
  AContext.Connection.IOHandler.ReadTimeout := 5000;
  try
    B := AContext.Connection.IOHandler.ReadByte;
  except
    Exit;
  end;

  if B <> Ord(STX) then
    Exit;

  SetLength(Buf, 0);
  CalcLrc := 0;
  repeat
    B := AContext.Connection.IOHandler.ReadByte;
    CalcLrc := CalcLrc xor B;
    if B = Ord(ETX) then
      Break;
    SetLength(Buf, Length(Buf) + 1);
    Buf[High(Buf)] := B;
    if Length(Buf) > 8192 then
      Exit;
  until False;

  RecvLrc := AContext.Connection.IOHandler.ReadByte;
  SetLength(AckBytes, 1);
  if RecvLrc <> CalcLrc then
  begin
    AckBytes[0] := Ord(NAK);
    AContext.Connection.IOHandler.Write(AckBytes);
    Exit;
  end;

  // 1. Potrdi sprejem zahtevka z binarnim ACK (0x06)
  AckBytes[0] := Ord(ACK);
  AContext.Connection.IOHandler.Write(AckBytes);

  SetLength(Payload, Length(Buf));
  if Length(Buf) > 0 then
    Move(Buf[0], Payload[1], Length(Buf));

  // Cancel paket '23000000'
  if Copy(Payload, 1, 2) = '23' then
    Exit;

  Parts := string(Payload).Split([Char(FS)]);
  TermId := '00';
  SrcId := '00';
  SeqNum := '0001';
  TransType := '01';
  TransNum := '000001';
  AmountStr := '0';
  CurStr := '978';

  if (Length(Parts) > 0) and (Length(Parts[0]) >= 12) then
  begin
    TermId := AnsiString(Copy(Parts[0], 3, 2));
    SrcId := AnsiString(Copy(Parts[0], 5, 2));
    SeqNum := AnsiString(Copy(Parts[0], 7, 4));
    TransType := AnsiString(Copy(Parts[0], 11, 2));
    if Length(Parts[0]) >= 21 then
      TransNum := AnsiString(Copy(Parts[0], 16, 6));
  end;
  if Length(Parts) > 1 then
    AmountStr := AnsiString(Parts[1]);
  if Length(Parts) > 5 then
    CurStr := AnsiString(Parts[5]);

  // 2. Pošlji vmesno sporoèilo 25 (Hold / Display na POS zaslonu) in poèakaj ACK
  Sleep(25);
  HoldPayload := '25' + TermId + SrcId + '01' + 'PRISLONITE KARTICO (SIMULATOR)' + FS + '01';
  AContext.Connection.IOHandler.Write(BuildFrame(HoldPayload));
  WaitClientAck(AContext, 2000);

  // 3. Pošlji konèni odgovor 10 (Approved) in poèakaj ACK
  Sleep(35);
  FinalPayload := BuildMessage10Payload(TermId, SrcId, SeqNum, TransType, TransNum, AmountStr, CurStr, OutRrn, OutAuth);
  AContext.Connection.IOHandler.Write(BuildFrame(FinalPayload));
  WaitClientAck(AContext, 2000);
end;

end.
