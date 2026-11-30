{$StackFrames On}
/// <summary>Asynchroniczne pobieranie i dekodowanie rzeczywistych depesz METAR z serwisu <c>aviationweather.gov</c>.</summary>
Unit MetarU;

Interface

 Uses
  SimWeatherU, RouteBridgeU, LocalizationU,
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Net.HttpClient,
  Data.DB, FireDAC.Comp.Client, FlightDatabaseU, AppLogU;

 Type
  /// <summary>Wątek roboczy pobierający pojedynczą depeszę METAR przez HTTP i dekodujący odpowiedź JSON.</summary>
  TMetarWorker = Class(TThread)
   Protected
    /// <summary>Wykonuje zapytanie HTTP do API METAR i zapisuje wynik lub komunikat błędu w polach wątku.</summary>
    Procedure Execute; Override;
   Public
    /// <summary>Kod ICAO stacji, dla której pobierany jest raport.</summary>
    Station : String;
    /// <summary>Nazwa tabeli zdarzenia w bazie (<c>trip_liftoffs</c> lub <c>trip_touchdowns</c>).</summary>
    TableName : String;
    /// <summary>Zdekodowana surowa treść depeszy METAR.</summary>
    ReportText : String;
    /// <summary>Czas obserwacji wybranej depeszy w formacie ISO 8601 UTC.</summary>
    ObservedUTC : String;
    /// <summary>Czas pobrania odpowiedzi w formacie ISO 8601 UTC.</summary>
    FetchedUTC : String;
    /// <summary>Komunikat błędu w przypadku niepowodzenia pobrania lub parsowania.</summary>
    Error : String;
    /// <summary>Identyfikator wiersza zdarzenia w tabeli <see cref="TableName"/>.</summary>
    RowID : Integer;
    /// <summary>Opcjonalny docelowy czas UTC dla zapytań historycznych.</summary>
    TargetUTC : String;
    /// <summary>Surowa odpowiedź JSON zwrócona przez serwer.</summary>
    JSON : String;
    /// <summary>Adres URL punktu końcowego API METAR.</summary>
    Endpoint : String;
    /// <summary>Tworzy uśpiony wątek pobierania depeszy METAR dla wskazanej stacji i zdarzenia.</summary>
    /// <param name="ICAO">Czteroliterowy kod ICAO lotniska.</param>
    /// <param name="Table_">Nazwa tabeli zdarzenia w bazie danych.</param>
    /// <param name="ID">Identyfikator wiersza zdarzenia.</param>
    Constructor Create(Const ICAO, Table_ : String; ID : Integer);
  End;

/// <summary>Usługa zarządzająca pobieraniem bieżących i historycznych depesz METAR oraz współpracująca z usługą pogody symulatora.</summary>

  TMetarService = Class
   Private
    fSimWeather : TSimWeatherService;
    fDB         : TFlightDatabase;
    fWorker     : TMetarWorker;
    fNext       : UInt64;
    Procedure FinishRequest;
   Public
    /// <summary>Adres URL punktu końcowego API METAR (domyślnie <c>https://aviationweather.gov/api/data/metar</c>).</summary>
    Endpoint : String;
    /// <summary>Podłącza lub odłącza mostek <see cref="TRouteBridge"/> na potrzeby pobierania pogody z symulatora.</summary>
    /// <param name="Bridge">Instancja mostka lub <c>Nil</c> w celu odłączenia.</param>
    Procedure   AttachBridge(Bridge : TRouteBridge);
    /// <summary>Tworzy usługę METAR powiązaną ze wskazaną bazą danych lotów.</summary>
    /// <param name="DB">Baza danych lotów.</param>
    Constructor Create(DB : TFlightDatabase);
    /// <summary>Kończy bieżący wątek pobierania, zapisuje wynik i zwalnia powiązaną usługę pogody symulatora.</summary>
    Destructor  Destroy; Override;
    /// <summary>Oznacza zdarzenia startu i lądowania wybranego lotu do pobrania historycznych depesz METAR.</summary>
    /// <param name="Trip">Identyfikator lotu (trip) w bazie danych.</param>
    /// <exception cref="Exception">Zgłaszany, gdy lot nie zawiera zdarzeń z poprawnym kodem ICAO i czasem UTC.</exception>
    Procedure   RequestHistorical(Trip : Integer);
    /// <summary>Cyklicznie obsługuje kolejkę zapytań METAR, odbiera zakończone wątki oraz wywołuje <c>Tick</c> usługi pogody symulatora.</summary>
    Procedure   Tick;
  End;

/// <summary>Dekoduje najnowszą depeszę METAR dla wskazanej stacji z tablicy JSON zwróconej przez API.</summary>
/// <param name="JSON">Surowa odpowiedź JSON z serwisu METAR.</param>
/// <param name="Station">Kod ICAO szukanej stacji.</param>
/// <param name="ReportText">Zwracana surowa treść depeszy METAR.</param>
/// <param name="ObservedUTC">Zwracany czas obserwacji w formacie ISO 8601 UTC.</param>
/// <exception cref="Exception">Zgłaszany przy niepoprawnym JSON lub braku pasującej depeszy.</exception>

 Procedure DecodeMetar(Const JSON, Station : String; Out ReportText, ObservedUTC : String);
 /// <summary>Dekoduje najnowszą depeszę METAR niepóźniejszą niż <paramref name="TargetUTC"/> (w oknie do 3 godzin wstecz).</summary>
 /// <param name="JSON">Surowa odpowiedź JSON z serwisu METAR.</param>
 /// <param name="Station">Kod ICAO szukanej stacji.</param>
 /// <param name="TargetUTC">Docelowy czas UTC w formacie ISO 8601 lub pusty ciąg dla najnowszej depeszy.</param>
 /// <param name="ReportText">Zwracana surowa treść depeszy METAR.</param>
 /// <param name="ObservedUTC">Zwracany czas obserwacji w formacie ISO 8601 UTC.</param>
 /// <exception cref="Exception">Zgłaszany przy błędnej dacie docelowej, niepoprawnym JSON lub braku depeszy w oknie czasowym.</exception>
 Procedure DecodeMetarForTime(Const JSON, Station, TargetUTC : String; Out ReportText, ObservedUTC : String);

Implementation

 Function UTCNow : String;
  Begin
   Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
  End;

 Procedure DecodeMetar(Const JSON, Station : String; Out ReportText, ObservedUTC : String);
  Begin
   DecodeMetarForTime(JSON, Station, '', ReportText, ObservedUTC);
  End;

 Procedure DecodeMetarForTime(Const JSON, Station, TargetUTC : String; Out ReportText, ObservedUTC : String);
  Var
   v      : TJSONValue;
   Item   : TJSONValue;
   o      : TJSONObject;
   Epoch  : Int64;
   Best   : Int64;
   Target : Int64;
   DT     : TDateTime;
  Begin
   ReportText  := '';
   ObservedUTC := '';
   Best        := -1;
   Target      := High(Int64);
   If TargetUTC <> '' Then
    Begin
     If Not TryISO8601ToDate(TargetUTC, DT, True) Then
      Raise Exception.Create(Tr('Invalid METAR target UTC'));
     Target := DateTimeToUnix(DT, True);
    End;
   v := TJSONObject.ParseJSONValue(JSON);
   Try
    If Not(v Is TJSONArray) Then
     Raise Exception.Create(Tr('Invalid METAR JSON'));
    For Item In TJSONArray(v) Do
     If Item Is TJSONObject Then
      Begin
       o := TJSONObject(Item);
       If (o.GetValue('icaoId') <> Nil) And SameText(o.GetValue('icaoId').Value, Station) And (o.GetValue('obsTime') <> Nil) And TryStrToInt64(o.GetValue('obsTime').Value, Epoch) And (Epoch <= Target) And ((TargetUTC = '') Or (Target - Epoch <= 10800)) And (Epoch > Best) Then
        Begin
         If o.GetValue('rawOb') <> Nil Then
          Begin
           ReportText  := o.GetValue('rawOb').Value;
           ObservedUTC := DateToISO8601(UnixToDateTime(Epoch, True), True);
           Best        := Epoch;
          End;
        End;
      End;
    If (Trim(ReportText) = '') Or (ObservedUTC = '') Then
     Raise Exception.Create(Tr('No valid METAR for ') + Station + Tr(' at requested time'));
   Finally
    v.Free;
   End;
  End;

 Constructor TMetarWorker.Create(Const ICAO, Table_ : String; ID : Integer);
  Begin
   Inherited Create(True);
   FreeOnTerminate := False;
   Station         := ICAO;
   TableName       := Table_;
   RowID           := ID;
   Endpoint        := 'https://aviationweather.gov/api/data/metar';
  End;

 Procedure TMetarWorker.Execute;
  Var
   HTTP : THTTPClient;
   r    : IHTTPResponse;
   URL  : String;
   DT   : TDateTime;
  Begin
   HTTP := Nil;
   Try
    Try
     HTTP                   := THTTPClient.Create;
     HTTP.UserAgent         := 'MSFSFDR-VCL/1.0';
     HTTP.ConnectionTimeout := 3000;
     HTTP.ResponseTimeout   := 5000;
     URL                    := Endpoint + '?ids=' + Station + '&format=json';
     If TargetUTC <> '' Then
      Begin
       If Not TryISO8601ToDate(TargetUTC, DT, True) Then
        Raise Exception.Create(Tr('Invalid historical date'));
       URL := URL + '&hours=3&date=' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss"Z"', DT);
      End;
     r          := HTTP.Get(URL);
     FetchedUTC := UTCNow;
     If r.StatusCode <> 200 Then
      Raise Exception.CreateFmt('METAR HTTP %d', [r.StatusCode]);
     JSON := r.ContentAsString;
     DecodeMetarForTime(JSON, Station, TargetUTC, ReportText, ObservedUTC);
    Except
     On E : Exception Do
      Begin
       Error      := E.Message;
       FetchedUTC := UTCNow;
      End;
    End;
   Finally
    HTTP.Free;
   End;
  End;

 Procedure TMetarService.AttachBridge(Bridge : TRouteBridge);
  Begin
   FreeAndNil(fSimWeather);
   If Bridge <> Nil Then
    fSimWeather := TSimWeatherService.Create(fDB, Bridge);
  End;

 Constructor TMetarService.Create(DB : TFlightDatabase);
  Begin
   Inherited Create;
   fDB      := DB;
   Endpoint := 'https://aviationweather.gov/api/data/metar';
  End;

 Procedure TMetarService.FinishRequest;
  Var
   Status : String;
  Begin
   Try
    Status := 'ok';
    If fWorker.Error <> '' Then
     Status := 'unavailable';
    fDB.Connection.ExecSQL('update ' + fWorker.TableName + ' set metar_text=:r,metar_station=:s,metar_observed_utc=:o,metar_fetched_utc=:f,metar_source=:src,metar_status=:st,metar_error=:e where id=:id', [fWorker.ReportText, fWorker.Station, fWorker.ObservedUTC, fWorker.FetchedUTC, 'aviationweather.gov', Status, fWorker.Error, fWorker.RowID]);
    StoreRealWeather(fDB.Connection, fWorker.TableName, fWorker.RowID, fWorker.Station, fWorker.ReportText, fWorker.ObservedUTC, fWorker.FetchedUTC, Status, fWorker.Error, fWorker.JSON);
    If fWorker.Error <> '' Then
     Log(1, 'METAR ' + fWorker.Station + ': ' + fWorker.Error);
   Finally
    FreeAndNil(fWorker);
   End;
  End;

 Destructor TMetarService.Destroy;
  Begin
   FreeAndNil(fSimWeather);
   If fWorker <> Nil Then
    Begin
     fWorker.Terminate;
     fWorker.WaitFor;
     Try
      FinishRequest;
     Except
      On E : Exception Do
       Begin
        Log(1, 'METAR shutdown: ' + E.Message);
        FreeAndNil(fWorker);
       End;
     End;
    End;
   Inherited;
  End;

 Procedure TMetarService.RequestHistorical(Trip : Integer);
  Const
   Tables : Array [0..1] Of String = ('trip_liftoffs', 'trip_touchdowns');
  Var
   q      : TFDQuery;
   Table_ : String;
   Time   : String;
   p      : Integer;
   Count  : Integer;
   DT     : TDateTime;
  Begin
   Count := 0;
   q     := TFDQuery.Create(Nil);
   Try
    q.Connection := fDB.Connection;
    For Table_ In Tables Do
     Begin
      q.Close;
      q.Open('select id,time_zulu from ' + Table_ + ' where trip=:t and icao is not null and length(icao)=4 and coalesce(metar_status,'''')<>''fetching''', [Trip]);
      While Not q.Eof Do
       Begin
        Time := q.FieldByName('time_zulu').AsString;
        p    := Pos('_', Time);
        If p > 0 Then
         SetLength(Time, p - 1);
        If TryISO8601ToDate(Time, DT, True) Then
         Begin
          fDB.Connection.ExecSQL('update ' + Table_ + ' set metar_status=''historical_pending'',metar_requested_utc=:u,metar_target_utc=:target where id=:id', [UTCNow, DateToISO8601(DT, True), q.FieldByName('id').AsInteger]);
          Inc(Count);
         End;
        q.Next;
       End;
     End;
   Finally
    q.Free;
   End;
   If Count = 0 Then
    Raise Exception.Create(Tr('Brak zdarzen z rozpoznanym ICAO i poprawnym czasem UTC.'));
   fNext := 0;
  End;

 Procedure TMetarService.Tick;
  Const
   Tables : Array [0..1] Of String = ('trip_liftoffs', 'trip_touchdowns');
  Var
   q       : TFDQuery;
   Table_  : String;
   Station : String;
   Target  : String;
   ID      : Integer;
   i       : Integer;
   Valid   : Boolean;
  Begin
   If fSimWeather <> Nil Then
    fSimWeather.Tick;
   If fWorker <> Nil Then
    Begin
     If WaitForSingleObject(fWorker.Handle, 0) <> WAIT_OBJECT_0 Then
      Exit;
     FinishRequest;
    End;
   If GetTickCount64 < fNext Then
    Exit;
   fNext := GetTickCount64 + 2000;
   q     := TFDQuery.Create(Nil);
   Try
    q.Connection := fDB.Connection;
    For Table_ In Tables Do
     Begin
      // Never backfill historical flights with today's weather.
      fDB.Connection.ExecSQL('update ' + Table_ + ' set metar_status=''unavailable'',metar_error=''Capture expired'' where metar_status=''awaiting_airport'' and julianday(''now'')-julianday(metar_requested_utc)>0.0034722222');
      q.Close;
      q.Open('select id,icao,metar_target_utc from ' + Table_ + ' where metar_status in (''awaiting_airport'',''historical_pending'') and icao is not null and length(icao)>0 order by id limit 1');
      If q.IsEmpty Then
       Continue;
      Station := UpperCase(Trim(q.FieldByName('icao').AsString));
      Valid   := Length(Station) = 4;
      For i   := 1 To Length(Station) Do
       Valid  := Valid And CharInSet(Station[i], ['A'..'Z', '0'..'9']);
      ID      := q.FieldByName('id').AsInteger;
      Target  := q.FieldByName('metar_target_utc').AsString;
      q.Close;
      If Not Valid Then
       Begin
        fDB.Connection.ExecSQL('update ' + Table_ + ' set metar_status=''unavailable'',metar_error=''Invalid ICAO'' where id=:id', [ID]);
        Continue;
       End;
      fDB.Connection.ExecSQL('update ' + Table_ + ' set metar_status=''fetching'',metar_station=:s,metar_source=''aviationweather.gov'' where id=:id', [Station, ID]);
      fWorker           := TMetarWorker.Create(Station, Table_, ID);
      fWorker.Endpoint  := Endpoint;
      fWorker.TargetUTC := Target;
      fWorker.Start;
      Break;
     End;
   Finally
    q.Free;
   End;
  End;

End.
