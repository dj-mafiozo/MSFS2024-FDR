{$StackFrames On}
/// <summary>
/// Klient HTTP (WinHTTP) do komunikacji z lokalnym lub zdalnym serwerem Ollama
/// na potrzeby pobierania listy modeli oraz generowania raportów analizy lotu.
/// </summary>
Unit OllamaAnalysisU;

Interface

 Uses
  System.SysUtils, System.Classes, LocalizationU;

 Type
  /// <summary>
  /// Wątek roboczy pobierający w tle listę dostępnych modeli z serwera Ollama.
  /// </summary>
  /// <remarks>
  /// Tworzony w stanie wstrzymanym (<c>CreateSuspended = True</c>) z <c>FreeOnTerminate = False</c>.
  /// Destruktor automatycznie przerywa żądanie, czeka na zakończenie wątku i zwalnia <see cref="Models"/>.
  /// </remarks>
  /// <threadsafety static="true" instance="false"/>
  TOllamaModelsThread = Class(TThread)
   Private
    fBaseURL : String;
   Protected
    /// <summary>
    /// Pobiera listę modeli wywołując <see cref="ListOllamaModels"/> i zapisuje wynik lub błąd.
    /// </summary>
    Procedure Execute; Override;
   Public
    /// <summary>
    /// Posortowana lista nazw modeli zwrócona przez serwer Ollama (własność tego wątku).
    /// </summary>
    /// <value>Instancja <see cref="TStringList"/> lub <c>nil</c>, jeśli wystąpił błąd.</value>
    Models : TStringList;
    /// <summary>
    /// Komunikat błędu pobierania listy modeli lub pusty napis przy powodzeniu.
    /// </summary>
    /// <value>Treść komunikatu błędu.</value>
    Error : String;
    /// <summary>
    /// Inicjalizuje wątek pobierania modeli dla wskazanego adresu bazowego serwera Ollama.
    /// </summary>
    /// <param name="BaseURL">Bazowy adres HTTP/HTTPS serwera (pusty oznacza <c>http://localhost:11434</c>).</param>
    Constructor Create(Const BaseURL : String);
    /// <summary>
    /// Przerywa operację, oczekuje na zakończenie wątku i zwalnia listę <see cref="Models"/>.
    /// </summary>
    Destructor  Destroy; Override;
  End;

/// <summary>
/// Wyznacza pełny adres punktu końcowego <c>/api/tags</c> dla serwera Ollama.
/// </summary>
/// <param name="BaseURL">Bazowy adres serwera Ollama (lub pusty dla domyślnego localhost).</param>
/// <returns>Znormalizowany adres URL do pobierania listy modeli.</returns>
/// <exception cref="Exception">Zgłaszany, gdy <paramref name="BaseURL"/> jest nieprawidłowym adresem HTTP/HTTPS.</exception>

 Function OllamaModelsURL(Const BaseURL : String) : String;

 /// <summary>
 /// Synchronicznie pobiera posortowaną listę nazw modeli z serwera Ollama.
 /// </summary>
 /// <remarks>
 /// Operacja ma stały limit czasu 5 sekund i obsługuje anulowanie przez funkcję zwrotną
 /// <paramref name="Cancelled"/>. Wywołujący przejmuje własność zwróconej listy <see cref="TStringList"/>.
 /// </remarks>
 /// <param name="BaseURL">Bazowy adres serwera Ollama.</param>
 /// <param name="Cancelled">Opcjonalny predykat zwracający <c>True</c>, gdy operację należy przerwać.</param>
 /// <returns>Posortowana, bez duplikatów lista nazw dostępnych modeli.</returns>
 /// <exception cref="Exception">Zgłaszany przy anulowaniu, przekroczeniu czasu, błędzie HTTP lub nieprawidłowym JSON.</exception>
 Function ListOllamaModels(Const BaseURL : String; Const Cancelled : TFunc<Boolean>) : TStringList;

 /// <summary>
 /// Wyznacza i waliduje pełny adres punktu końcowego <c>/api/chat</c> dla serwera Ollama.
 /// </summary>
 /// <remarks>
 /// Odrzuca adresy z protokołem innym niż HTTP/HTTPS oraz adresy zawierające parametry zapytania,
 /// fragmenty lub dane logowania.
 /// </remarks>
 /// <param name="BaseURL">Bazowy adres serwera Ollama (pusty przyjmuje <c>http://localhost:11434</c>).</param>
 /// <returns>Znormalizowany adres URL zakończony ścieżką <c>/api/chat</c>.</returns>
 /// <exception cref="Exception">Zgłaszany, gdy adres nie spełnia wymagań walidacji.</exception>
 Function OllamaChatURL(Const BaseURL : String) : String;

 /// <summary>
 /// Wysyła prompt do punktu końcowego <c>/api/chat</c> serwera Ollama i zwraca wygenerowaną odpowiedź.
 /// </summary>
 /// <remarks>
 /// Wywołanie realizowane jest bez strumieniowania (<c>stream = false</c>) z kontrolą limitu czasu
 /// i możliwością przerwania żądania WinHTTP przez <paramref name="Cancelled"/>.
 /// </remarks>
 /// <param name="BaseURL">Bazowy adres serwera Ollama.</param>
 /// <param name="Model">Nazwa modelu zarejestrowanego w Ollama.</param>
 /// <param name="Prompt">Treść wiadomości użytkownika (prompt analityczny).</param>
 /// <param name="TimeoutSeconds">Limit czasu oczekiwania na odpowiedź w sekundach.</param>
 /// <param name="ContextTokens">Rozmiar kontekstu (<c>num_ctx</c>) w tokenach.</param>
 /// <param name="Cancelled">Opcjonalny predykat anulowania operacji.</param>
 /// <returns>Treść wygenerowanej odpowiedzi tekstowej modelu.</returns>
 /// <exception cref="Exception">Zgłaszany przy braku modelu, anulowaniu, przekroczeniu limitu czasu, błędzie HTTP lub pustej odpowiedzi.</exception>
 Function GenerateOllama(Const BaseURL, Model, Prompt : String; TimeoutSeconds, ContextTokens : Integer; Const Cancelled : TFunc<Boolean>) : String;

Implementation

 Uses
  Winapi.Windows, Winapi.WinHTTP, System.JSON,
  System.SyncObjs, System.Net.URLClient;

 Type
  TOllamaHTTP = Class(TThread)
   Private
    fLock    : TCriticalSection;
    fRequest : HINTERNET;
    fAborted : Boolean;
    fURL     : String;
    fBody    : String;
   Protected
    Procedure Execute; Override;
   Public
    Text  : String;
    Error : String;
    Constructor Create(Const URL, Body : String);
    Destructor  Destroy; Override;
    Procedure   AbortRequest;
  End;

 Function OllamaChatURL(Const BaseURL : String) : String;
  Var
   u : TURI;
  Begin
   Result := Trim(BaseURL);
   If Result = '' Then
    Result := 'http://localhost:11434';
   u       := TURI.Create(Result);
   If Not(SameText(u.Scheme, 'http') Or SameText(u.Scheme, 'https')) Or (u.Host = '') Or (u.Query <> '') Or (u.Fragment <> '') Or (u.Username <> '') Then
    Raise Exception.Create(Tr('Ollama: podaj adres HTTP/HTTPS serwera bez query, fragmentu i danych logowania.'));
   While (Result <> '') And (Result[Length(Result)] = '/') Do
    Delete(Result, Length(Result), 1);
   If Not SameText(Copy(Result, Length(Result) - 8, 9), '/api/chat') Then
    Result := Result + '/api/chat';
  End;

 Function OllamaModelsURL(Const BaseURL : String) : String;
  Begin
   Result := OllamaChatURL(BaseURL);
   Result := Copy(Result, 1, Length(Result) - 4) + 'tags';
  End;

 Constructor TOllamaModelsThread.Create(Const BaseURL : String);
  Begin
   Inherited Create(True);
   FreeOnTerminate := False;
   fBaseURL        := BaseURL;
  End;

 Destructor TOllamaModelsThread.Destroy;
  Begin
   Terminate;
   WaitFor;
   Models.Free;
   Inherited;
  End;

 Procedure TOllamaModelsThread.Execute;
  Begin
   Try
    Models := ListOllamaModels(fBaseURL,
    Function : Boolean
    Begin
    Result := Terminated;
    End);
   Except
    On E : Exception Do
     Error := E.Message;
   End;
  End;

 Constructor TOllamaHTTP.Create(Const URL, Body : String);
  Begin
   Inherited Create(True);
   FreeOnTerminate := False;
   fLock           := TCriticalSection.Create;
   fURL            := URL;
   fBody           := Body;
  End;

 Procedure TOllamaHTTP.AbortRequest;
  Begin
   fLock.Acquire;
   Try
    fAborted := True;
    If fRequest <> Nil Then
     Begin
      WinHttpCloseHandle(fRequest);
      fRequest := Nil;
     End;
   Finally
    fLock.Release;
   End;
  End;

 Destructor TOllamaHTTP.Destroy;
  Begin
   AbortRequest;
   WaitFor;
   fLock.Free;
   Inherited;
  End;

 Procedure TOllamaHTTP.Execute;
  Var
   Session    : HINTERNET;
   Connection : HINTERNET;
   Request    : HINTERNET;
   u          : TURI;
   Flags      : DWORD;
   Status     : DWORD;
   Size       : DWORD;
   Available  : DWORD;
   Read       : DWORD;
   Method     : String;
   Data       : TBytes;
   Buffer     : TBytes;
   Output     : TMemoryStream;

   Procedure Check(b : BOOL);
    Begin
     If Not b Then
      RaiseLastOSError;
    End;

  Begin
   Session    := Nil;
   Connection := Nil;
   Output     := TMemoryStream.Create;
   Try
    Try
     u       := TURI.Create(fURL);
     Session := WinHttpOpen('MSFSFDR/1.0', WINHTTP_ACCESS_TYPE_NO_PROXY, Nil, Nil, 0);
     Check(Session <> Nil);
     Check(WinHttpSetTimeouts(Session, 5000, 5000, 5000, 1800000));
     Connection := WinHttpConnect(Session, PChar(u.Host), u.Port, 0);
     Check(Connection <> Nil);
     Flags := 0;
     If SameText(u.Scheme, 'https') Then
      Flags := WINHTTP_FLAG_SECURE;
     Method := 'POST';
     If fBody = '' Then
      Method := 'GET';
     Request := WinHttpOpenRequest(Connection, PChar(Method), PChar(u.Path), Nil, Nil, Nil, Flags);
     Check(Request <> Nil);
     fLock.Acquire;
     Try
      If fAborted Then
       Begin
        WinHttpCloseHandle(Request);
        Raise Exception.Create(Tr('Analiza anulowana.'));
       End;
      fRequest := Request;
     Finally
      fLock.Release;
     End;
     Data := TEncoding.UTF8.GetBytes(fBody);
     If Length(Data) > 0 Then
      Check(WinHttpSendRequest(Request, 'Content-Type: application/json; charset=utf-8'#13#10, DWORD( -1), @Data[0], Length(Data), Length(Data), 0))
     Else
      Check(WinHttpSendRequest(Request, Nil, 0, Nil, 0, 0, 0));
     Check(WinHttpReceiveResponse(Request, Nil));
     Size := SizeOf(Status);
     Check(WinHttpQueryHeaders(Request, WINHTTP_QUERY_STATUS_CODE Or WINHTTP_QUERY_FLAG_NUMBER, Nil, @Status, Size, Nil));
     Repeat
      Available := 0;
      Check(WinHttpQueryDataAvailable(Request, @Available));
      If Available = 0 Then
       Break;
      If Output.Size + Available > 16 * 1024 * 1024 Then
       Raise Exception.Create(Tr('Ollama: odpowiedz przekracza 16 MB.'));
      SetLength(Buffer, Available);
      Check(WinHttpReadData(Request, Buffer[0], Available, @Read));
      If Read = 0 Then
       Break;
      Output.WriteBuffer(Buffer[0], Read);
     Until False;
     SetLength(Buffer, Output.Size);
     If Output.Size > 0 Then
      Move(Output.Memory^, Buffer[0], Output.Size);
     Text := TEncoding.UTF8.GetString(Buffer);
     If Status <> 200 Then
      Raise Exception.CreateFmt('Ollama HTTP %d: %s', [Status, Copy(Text, 1, 2000)]);
    Except
     On E : Exception Do
      Error := E.Message;
    End;
   Finally
    AbortRequest;
    If Connection <> Nil Then
     WinHttpCloseHandle(Connection);
    If Session <> Nil Then
     WinHttpCloseHandle(Session);
    Output.Free;
   End;
  End;

 Function ListOllamaModels(Const BaseURL : String; Const Cancelled : TFunc<Boolean>) : TStringList;
  Var
   Worker  : TOllamaHTTP;
   Started : UInt64;
   JSON    : TJSONValue;
   Models  : TJSONValue;
   Item    : TJSONValue;
   Name    : TJSONValue;
  Begin
   Result := Nil;
   Worker := TOllamaHTTP.Create(OllamaModelsURL(BaseURL), '');
   Try
    Worker.Start;
    Started := GetTickCount64;
    While WaitForSingleObject(Worker.Handle, 50) = WAIT_TIMEOUT Do
     Begin
      If Assigned(Cancelled) And Cancelled() Then
       Begin
        Worker.AbortRequest;
        Raise Exception.Create(Tr('Pobieranie modeli anulowane.'));
       End;
      If GetTickCount64 - Started >= 5000 Then
       Begin
        Worker.AbortRequest;
        Raise Exception.Create(Tr('Ollama: limit czasu pobierania modeli.'));
       End;
     End;
    If Worker.Error <> '' Then
     Raise Exception.Create(Worker.Error);
    JSON := TJSONObject.ParseJSONValue(Worker.Text);
    Try
     If Not(JSON Is TJSONObject) Then
      Raise Exception.Create(Tr('Ollama: nieprawidlowa lista modeli.'));
     Name := TJSONObject(JSON).GetValue('error');
     If Name <> Nil Then
      Raise Exception.Create(Tr('Ollama: ') + Name.Value);
     Models := TJSONObject(JSON).GetValue('models');
     If Not(Models Is TJSONArray) Then
      Raise Exception.Create(Tr('Ollama: brak listy models.'));
     Result               := TStringList.Create;
     Result.CaseSensitive := True;
     Result.Sorted        := True;
     Result.Duplicates    := dupIgnore;
     Try
      For Item In TJSONArray(Models) Do
       Begin
        If Not(Item Is TJSONObject) Then
         Raise Exception.Create(Tr('Ollama: nieprawidlowy model.'));
        Name := TJSONObject(Item).GetValue('name');
        If Not(Name Is TJSONString) Or (Trim(Name.Value) = '') Then
         Raise Exception.Create(Tr('Ollama: brak nazwy modelu.'));
        Result.Add(Name.Value);
       End;
     Except
      FreeAndNil(Result);
      Raise;
     End;
    Finally
     JSON.Free;
    End;
   Finally
    Worker.Free;
   End;
  End;

 Function GenerateOllama(Const BaseURL, Model, Prompt : String; TimeoutSeconds, ContextTokens : Integer; Const Cancelled : TFunc<Boolean>) : String;
  Var
   Body     : TJSONObject;
   Message  : TJSONObject;
   Options  : TJSONObject;
   Messages : TJSONArray;
   Worker   : TOllamaHTTP;
   Started  : UInt64;
   JSON     : TJSONValue;
   v        : TJSONValue;
  Begin
   If Trim(Model) = '' Then
    Raise Exception.Create(Tr('Ollama: wpisz nazwe zainstalowanego modelu w ustawieniach AI.'));
   Body := TJSONObject.Create;
   Try
    Options := TJSONObject.Create;
    Options.AddPair('num_ctx', TJSONNumber.Create(ContextTokens));
    Body.AddPair('options', Options);
    Body.AddPair('model', Trim(Model));
    Body.AddPair('stream', TJSONBool.Create(False));
    Message := TJSONObject.Create;
    Message.AddPair('role', 'user');
    Message.AddPair('content', Prompt);
    Messages := TJSONArray.Create;
    Messages.AddElement(Message);
    Body.AddPair('messages', Messages);
    Worker := TOllamaHTTP.Create(OllamaChatURL(BaseURL), Body.ToJSON);
   Finally
    Body.Free;
   End;
   Try
    Worker.Start;
    Started := GetTickCount64;
    While WaitForSingleObject(Worker.Handle, 50) = WAIT_TIMEOUT Do
     Begin
      If Assigned(Cancelled) And Cancelled() Then
       Begin
        Worker.AbortRequest;
        Raise Exception.Create(Tr('Analiza anulowana.'));
       End;
      If GetTickCount64 - Started >= UInt64(TimeoutSeconds) * 1000 Then
       Begin
        Worker.AbortRequest;
        Raise Exception.Create(Tr('Przekroczono limit czasu analizy Ollama.'));
       End;
     End;
    If Assigned(Cancelled) And Cancelled() Then
     Raise Exception.Create(Tr('Analiza anulowana.'));
    If Worker.Error <> '' Then
     Raise Exception.Create(Worker.Error);
    JSON := TJSONObject.ParseJSONValue(Worker.Text);
    Try
     If Not(JSON Is TJSONObject) Then
      Raise Exception.Create(Tr('Ollama: nieprawidlowa odpowiedz JSON.'));
     v := TJSONObject(JSON).GetValue('error');
     If v <> Nil Then
      Raise Exception.Create(Tr('Ollama: ') + v.Value);
     v := TJSONObject(JSON).GetValue('done');
     If Not(v Is TJSONBool) Or Not TJSONBool(v).AsBoolean Then
      Raise Exception.Create(Tr('Ollama: niekompletna odpowiedz.'));
     v := TJSONObject(JSON).GetValue('message');
     If Not(v Is TJSONObject) Then
      Raise Exception.Create(Tr('Ollama: brak wiadomosci odpowiedzi.'));
     v := TJSONObject(v).GetValue('content');
     If Not(v Is TJSONString) Or (Trim(v.Value) = '') Then
      Raise Exception.Create(Tr('Ollama: pusty raport.'));
     Result := v.Value;
    Finally
     JSON.Free;
    End;
   Finally
    Worker.Free;
   End;
  End;

End.
