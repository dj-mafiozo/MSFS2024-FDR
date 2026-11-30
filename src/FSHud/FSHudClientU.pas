{$StackFrames On}
/// <summary>Wątkowy klient WebSocket (tylko do odczytu) odbierający komunikaty z lokalnego panelu FSHud (<c>localhost:19786</c>).</summary>
Unit FSHudClientU;

Interface

 Uses
  LocalizationU, System.Classes, System.SysUtils, System.JSON, System.SyncObjs, System.Generics.Collections;

 Type
  /// <summary>Pojedynczy komunikat odebrany z panelu FSHud i zakolejkowany do zapisu w bazie lotów.</summary>
  TFSHudMessage = Record
   /// <summary>Czas zegarowy UTC (ISO 8601) odebrania komunikatu przez klienta.</summary>
   CapturedUTC : String;
   /// <summary>Oczyszczony ładunek JSON obiektu <c>MessageData</c>.</summary>
   Payload : String;
   /// <summary>Typ komunikatu (wartość pola <c>DataType</c>, np. <c>RadioMessagesData</c>).</summary>
   Kind : String;
  End;

/// <summary>Wątek roboczy utrzymujący połączenie WebSocket z lokalnym serwerem FSHud i buforujący odebrane wiadomości.</summary>

  TFSHudClient = Class(TThread)
   Private
    fLock   : TCriticalSection;
    fQueue  : TQueue<TFSHudMessage>;
    fSocket : Pointer;
    fStatus : String;
    Procedure Connection;
    Procedure Status(Const Value : String);
   Protected
    /// <summary>Główna pętla wątku nawiązująca i odnawiająca połączenie z serwerem FSHud do czasu zakończenia.</summary>
    Procedure Execute; Override;
   Public
    /// <summary>Tworzy uśpiony wątek klienta FSHud ze statusem początkowym <c>connecting</c>.</summary>
    Constructor Create;
    /// <summary>Przerywa połączenie, oczekuje na zakończenie wątku i zwalnia zasoby synchronizacji oraz kolejki.</summary>
    Destructor  Destroy; Override;
    /// <summary>Sygnalizuje zakończenie wątku i zamyka aktywny uchwyt gniazda WebSocket, aby natychmiast przerwać oczekiwanie na dane.</summary>
    Procedure   Abort;
    /// <summary>Parsuje pojedynczą wiadomość JSON z FSHud, obsługuje walidację wersji i dodaje obsługiwane typy do kolejki.</summary>
    /// <param name="JSON">Odszyfrowany komunikat JSON z panelu FSHud.</param>
    /// <exception cref="Exception">Zgłaszany przy niepoprawnym JSON, odrzuceniu wersji panelu lub przepełnieniu kolejki (limit 256).</exception>
    Procedure   Accept(Const JSON : String);
    /// <summary>Pobiera i opróżnia wszystkie zakolejkowane komunikaty FSHud w sposób bezpieczny wątkowo.</summary>
    /// <returns>Tablica odebranych komunikatów w kolejności FIFO.</returns>
    Function    Take : TArray<TFSHudMessage>;
    /// <summary>Zwraca bieżący stan połączenia klienta (np. <c>connecting</c>, <c>connected</c>).</summary>
    /// <returns>Tekstowy identyfikator statusu połączenia.</returns>
    Function    GetStatus : String;
  End;

/// <summary>Określa, czy dany typ komunikatu FSHud (<c>DataType</c>) podlega rejestracji w bazie danych lotów.</summary>
/// <param name="Kind">Nazwa typu komunikatu FSHud.</param>
/// <returns><c>True</c>, jeśli typ komunikatu ma być zapisywany; w przeciwnym razie <c>False</c>.</returns>

 Function RecordFSHudKind(Const Kind : String) : Boolean;

Implementation

 Uses
  Winapi.Windows, System.Net.HttpClient, System.RegularExpressions, System.DateUtils, FSHudProtocolU;

 Type
  HINTERNET = Pointer;

 Function WinHttpOpen(Agent : PWideChar; Access : DWORD; Proxy, Bypass : PWideChar; Flags : DWORD) : HINTERNET; Stdcall; External 'winhttp.dll';

 Function WinHttpConnect(h : HINTERNET; Server : PWideChar; Port : Word; Reserved : DWORD) : HINTERNET; Stdcall; External 'winhttp.dll';

 Function WinHttpOpenRequest(h : HINTERNET; Verb, Path, Version, Referrer : PWideChar; Accept : Pointer; Flags : DWORD) : HINTERNET; Stdcall; External 'winhttp.dll';

 Function WinHttpSetTimeouts(h : HINTERNET; Resolve, Connect, Send, Receive : Integer) : BOOL; Stdcall; External 'winhttp.dll';

 Function WinHttpSetOption(h : HINTERNET; Option : DWORD; Data : Pointer; Size : DWORD) : BOOL; Stdcall; External 'winhttp.dll';

 Function WinHttpSendRequest(h : HINTERNET; Headers : PWideChar; Length : DWORD; Data : Pointer; Size, Total : DWORD; Context : NativeUInt) : BOOL; Stdcall; External 'winhttp.dll';

 Function WinHttpReceiveResponse(h : HINTERNET; Reserved : Pointer) : BOOL; Stdcall; External 'winhttp.dll';

 Function WinHttpWebSocketCompleteUpgrade(h : HINTERNET; Context : NativeUInt) : HINTERNET; Stdcall; External 'winhttp.dll';

 Function WinHttpWebSocketSend(h : HINTERNET; Kind : Integer; Buffer : Pointer; Length : DWORD) : DWORD; Stdcall; External 'winhttp.dll';

 Function WinHttpWebSocketReceive(h : HINTERNET; Buffer : Pointer; Length : DWORD; Out Received : DWORD; Out Kind : Integer) : DWORD; Stdcall; External 'winhttp.dll';

 Function WinHttpCloseHandle(h : HINTERNET) : BOOL; Stdcall; External 'winhttp.dll';

 Function RecordFSHudKind(Const Kind : String) : Boolean;
  Begin
   Result := (Kind = 'ApplicationStateMessage') Or (Kind = 'RadioMessagesData') Or (Kind = 'MenuStateMessageData') Or (Kind = 'FlightStepsMessage') Or (Kind = 'RadioPanelData') Or (Kind = 'RadioComChannelsMessageData') Or (Kind = 'FlightPlanningMessageData') Or (Kind = 'FlightSelectionDetailsMessage') Or (Kind = 'UserAircraftDetailsMessage');
  End;

 Constructor TFSHudClient.Create;
  Begin
   Inherited Create(True);
   fLock   := TCriticalSection.Create;
   fQueue  := TQueue<TFSHudMessage>.Create;
   fStatus := 'connecting';
  End;

 Destructor TFSHudClient.Destroy;
  Begin
   Abort;
   If Not Suspended Then
    WaitFor;
   fQueue.Free;
   fLock.Free;
   Inherited;
  End;

 Procedure TFSHudClient.Abort;
  Begin
   Terminate;
   fLock.Enter;
   Try
    If fSocket <> Nil Then
     WinHttpCloseHandle(fSocket);
    fSocket := Nil;
   Finally
    fLock.Leave;
   End;
  End;

 Procedure TFSHudClient.Status(Const Value : String);
  Begin
   fLock.Enter;
   Try
    fStatus := Value;
   Finally
    fLock.Leave;
   End;
  End;

 Function TFSHudClient.GetStatus : String;
  Begin
   fLock.Enter;
   Try
    Result := fStatus;
   Finally
    fLock.Leave;
   End;
  End;

 Procedure TFSHudClient.Accept(Const JSON : String);
  Var
   v       : TJSONValue;
   Data    : TJSONValue;
   Message : TFSHudMessage;
  Begin
   v := TJSONObject.ParseJSONValue(JSON);
   Try
    If Not(v Is TJSONObject) Then
     Raise Exception.Create(Tr('Invalid FSHud JSON'));
    Data := TJSONObject(v).GetValue('MessageData');
    If Not(Data Is TJSONObject) Then
     Exit;
    Message.Kind := TJSONObject(Data).GetValue<String>('DataType', '');
    If Message.Kind = 'ClientValidationResponseMessage' Then
     Begin
      If TJSONObject(Data).GetValue<Boolean>('IsValid', False) Then
       Status('connected')
      Else
       Raise Exception.Create(Tr('FSHud panel version rejected'));
      Exit;
     End;
    If Not RecordFSHudKind(Message.Kind) Then
     Exit;
    If Message.Kind = 'ApplicationStateMessage' Then
     Begin
      TJSONObject(Data).RemovePair('NetworkUrls').Free;
      TJSONObject(Data).RemovePair('MicrophoneRecordingStatus').Free;
      TJSONObject(Data).RemovePair('CloudTrafficSettingsState').Free;
      TJSONObject(Data).RemovePair('MsfsPanelZoomFactor').Free;
     End;
    If Message.Kind = 'FlightPlanningMessageData' Then
     TJSONObject(Data).RemovePair('CurrentSimBriefResponse').Free;
    Message.Payload     := Data.ToJSON;
    Message.CapturedUTC := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
    fLock.Enter;
    Try
     If fQueue.Count >= 256 Then
      Raise Exception.Create(Tr('FSHud receive queue full'));
     fQueue.Enqueue(Message);
    Finally
     fLock.Leave;
    End;
   Finally
    v.Free;
   End;
  End;

 Function TFSHudClient.Take : TArray<TFSHudMessage>;
  Var
   i : Integer;
  Begin
   fLock.Enter;
   Try
    SetLength(Result, fQueue.Count);
    For i      := 0 To High(Result) Do
     Result[i] := fQueue.Dequeue;
   Finally
    fLock.Leave;
   End;
  End;

 Procedure TFSHudClient.Connection;
  Var
   HTTP     : THTTPClient;
   HTML     : String;
   JS       : String;
   Key      : String;
   Version  : String;
   Frame    : String;
   m        : TMatch;
   Session  : HINTERNET;
   Server   : HINTERNET;
   Request  : HINTERNET;
   WS       : HINTERNET;
   Buffer   : Array [0..65535] Of Byte;
   Bytes    : TBytes;
   Stream   : TMemoryStream;
   Received : DWORD;
   Kind     : Integer;
  Begin
   Session := Nil;
   Server  := Nil;
   Request := Nil;
   WS      := Nil;
   Stream  := Nil;
   HTTP    := THTTPClient.Create;
   Try
    HTTP.ConnectionTimeout := 3000;
    HTTP.ResponseTimeout   := 3000;
    HTML                   := HTTP.Get('http://localhost:19786/').ContentAsString;
    m                      := TRegEx.Match(HTML, 'src="(main\.[a-zA-Z0-9]+\.js)"');
    If Not m.Success Then
     Raise Exception.Create(Tr('Unsupported FSHud panel entry'));
    JS := HTTP.Get('http://localhost:19786/' + m.Groups[1].Value).ContentAsString;
    m  := TRegEx.Match(JS, 'encryptionKey="([^"]{16})"');
    If Not m.Success Then
     Raise Exception.Create(Tr('Unsupported FSHud panel codec'));
    Key := m.Groups[1].Value;
    m   := TRegEx.Match(JS, '"name":"fshud-panel","version":"([^"]+)"');
    If Not m.Success Then
     Raise Exception.Create(Tr('FSHud panel version not found'));
    Version := m.Groups[1].Value;
    Session := WinHttpOpen('MSFS FDR read-only FSHud', 1, Nil, Nil, 0);
    If Session = Nil Then
     RaiseLastOSError;
    WinHttpSetTimeouts(Session, 3000, 3000, 3000, 10000);
    Server := WinHttpConnect(Session, 'localhost', 19786, 0);
    If Server = Nil Then
     RaiseLastOSError;
    Request := WinHttpOpenRequest(Server, 'GET', '/ws', Nil, Nil, Nil, 0);
    If Request = Nil Then
     RaiseLastOSError;
    If Not WinHttpSetOption(Request, 114, Nil, 0) Then
     RaiseLastOSError;
    If Not WinHttpSendRequest(Request, Nil, 0, Nil, 0, 0, 0) Then
     RaiseLastOSError;
    If Not WinHttpReceiveResponse(Request, Nil) Then
     RaiseLastOSError;
    WS := WinHttpWebSocketCompleteUpgrade(Request, 0);
    If WS = Nil Then
     RaiseLastOSError;
    fLock.Enter;
    Try
     fSocket := WS;
     If Terminated Then
      Exit;
    Finally
     fLock.Leave;
    End;
    Frame := FSHudEncode('{"MessageData":{"DataType":"ClientValidationRequestMessage","Version":"' + Version + '"}}', Key);
    Bytes := TEncoding.UTF8.GetBytes(Frame);
    If WinHttpWebSocketSend(WS, 2, @Bytes[0], Length(Bytes)) <> 0 Then
     Raise Exception.Create(Tr('FSHud handshake failed'));
    Stream := TMemoryStream.Create;
    While Not Terminated Do
     Begin
      If WinHttpWebSocketReceive(WS, @Buffer[0], SizeOf(Buffer), Received, Kind) <> 0 Then
       Raise Exception.Create(Tr('FSHud socket closed'));
      If Kind = 4 Then
       Exit;
      If Not(Kind In [2, 3]) Then
       Raise Exception.Create(Tr('Unsupported FSHud frame'));
      If Stream.Size + Received > 2 * 1024 * 1024 Then
       Raise Exception.Create(Tr('FSHud frame too large'));
      Stream.WriteBuffer(Buffer, Received);
      If Kind = 2 Then
       Begin
        SetLength(Bytes, Stream.Size);
        If Length(Bytes) > 0 Then
         Move(Stream.Memory^, Bytes[0], Length(Bytes));
        Accept(FSHudDecode(TEncoding.UTF8.GetString(Bytes), Key));
        Stream.Clear;
       End;
     End;
   Finally
    fLock.Enter;
    Try
     If fSocket = WS Then
      Begin
       If WS <> Nil Then
        WinHttpCloseHandle(WS);
       fSocket := Nil;
      End;
    Finally
     fLock.Leave;
    End;
    Stream.Free;
    If Request <> Nil Then
     WinHttpCloseHandle(Request);
    If Server <> Nil Then
     WinHttpCloseHandle(Server);
    If Session <> Nil Then
     WinHttpCloseHandle(Session);
    HTTP.Free;
   End;
  End;

 Procedure TFSHudClient.Execute;
  Var
   i : Integer;
  Begin
   While Not Terminated Do
    Begin
     Try
      Status('connecting');
      Connection;
      Status('disconnected');
     Except
      On E : Exception Do
       Status('unavailable: ' + E.Message);
     End;
     For i := 1 To 50 Do
      Begin
       If Terminated Then
        Exit;
       Sleep(100);
      End;
    End;
  End;

End.
