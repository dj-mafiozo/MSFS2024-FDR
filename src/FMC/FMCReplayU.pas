{$StackFrames On}
/// <summary>
/// Wczytuje z bazy danych historię ekranów FMC/MCDU dla wybranego lotu
/// i umożliwia szybkie wyszukiwanie stanu ekranu w dowolnej chwili odtwarzania.
/// </summary>
Unit FMCReplayU;

Interface

 Uses
  System.SysUtils, System.Generics.Collections, FMCScreensU, FireDAC.Comp.Client;

 Type
  /// <summary>
  /// Pojedynczy punkt osi czasu odtwarzania ekranu FMC/MCDU.
  /// </summary>
  TFMCSnapshot = Class
   /// <summary>Czas symulatora UTC w formacie <see cref="TDateTime"/>.</summary>
   Time : TDateTime;
   /// <summary>Klucz główny rekordu z tabeli <c>trip_fmc_screens</c>.</summary>
   ID : Int64;
   /// <summary>Zdekodowany ekran FMC (własność tego obiektu).</summary>
   Screen : TFMCScreen;
   /// <summary>Zwalnia powiązany obiekt <see cref="Screen"/>.</summary>
   Destructor Destroy; Override;
  End;

/// <summary>
/// Chronologiczna historia ekranów pojedynczego urządzenia CDU/MCDU.
/// </summary>

  TFMCDeviceHistory = Class
   /// <summary>Wyświetlana nazwa urządzenia w formacie <c>Provider / Device</c>.</summary>
   Name : String;
   /// <summary>Identyfikator dostawcy danych samolotu (np. <c>PMDGNG3</c>, <c>FenixA32X</c>).</summary>
   Provider : String;
   /// <summary>Identyfikator urządzenia CDU (np. <c>0</c>, <c>1</c>).</summary>
   Device : String;
   /// <summary>Posortowana chronologicznie lista migawek ekranu (własność tej klasy).</summary>
   Items : TObjectList<TFMCSnapshot>;
   /// <summary>Inicjalizuje pustą listę migawek urządzenia.</summary>
   Constructor Create;
   /// <summary>Zwalnia listę migawek <see cref="Items"/>.</summary>
   Destructor  Destroy; Override;
   /// <summary>
   /// Wyszukuje binarnie ostatnią migawkę zarejestrowaną w chwili <paramref name="Time"/> lub wcześniej.
   /// </summary>
   /// <param name="Time">Docelowy znacznik czasu odtwarzania (UTC).</param>
   /// <returns>Znaleziona migawka <see cref="TFMCSnapshot"/> lub <c>nil</c>, jeśli brak wcześniejszego wpisu.</returns>
   Function    AtTime(Time : TDateTime) : TFMCSnapshot;
  End;

/// <summary>
/// Kompletna historia wszystkich urządzeń FMC/MCDU zarejestrowanych w ramach jednego lotu.
/// </summary>

  TFMCHistory = Class
   /// <summary>Tytuł samolotu/lotu odczytany z tabeli <c>trips</c>.</summary>
   TripTitle : String;
   /// <summary>Lista historii poszczególnych urządzeń CDU/MCDU (własność tej klasy).</summary>
   Devices : TObjectList<TFMCDeviceHistory>;
   /// <summary>Inicjalizuje pustą listę urządzeń.</summary>
   Constructor Create;
   /// <summary>Zwalnia listę urządzeń <see cref="Devices"/>.</summary>
   Destructor  Destroy; Override;
   /// <summary>
   /// Wczytuje wszystkie zapisane ekrany FMC z tabeli <c>trip_fmc_screens</c> dla wskazanego lotu.
   /// </summary>
   /// <remarks>
   /// Czyści poprzednią zawartość, grupuje rekordy według dostawcy i urządzenia oraz sortuje
   /// migawki rosnąco według czasu i identyfikatora rekordu.
   /// </remarks>
   /// <param name="Connection">Aktywne połączenie FireDAC z bazą danych.</param>
   /// <param name="Trip">Identyfikator lotu (<c>trip</c>).</param>
   Procedure   Load(Connection : TFDConnection; Trip : Integer);
  End;

/// <summary>
/// Parsuje znacznik czasu rejestratora (ISO 8601 z opcjonalnym sufiksem dnia tygodnia po <c>_</c>) na UTC <see cref="TDateTime"/>.
/// </summary>
/// <param name="Text">Tekst znacznika czasu z kolumny <c>time_zulu</c>.</param>
/// <param name="Value">Wyjściowa wartość <see cref="TDateTime"/> w UTC.</param>
/// <returns><c>True</c>, jeśli parsowanie się powiodło; inaczej <c>False</c>.</returns>

 Function FMCTime(Const Text : String; Out Value : TDateTime) : Boolean;

 /// <summary>
 /// Wykrywa rodzinę samolotu (<c>A320</c>, <c>B777</c>, <c>B737</c>) na podstawie tytułu lotu i dostawcy.
 /// </summary>
 /// <param name="Title">Tytuł samolotu/lotu z bazy danych.</param>
 /// <param name="Provider">Identyfikator dostawcy danych samolotu.</param>
 /// <returns>Kod rodziny (<c>A320</c>, <c>B777</c>, <c>B737</c>) lub pusty napis, gdy rodzina jest nierozpoznana.</returns>
 Function DetectFMCFamily(Const Title, Provider : String) : String;

Implementation

 Uses
  System.DateUtils, System.Generics.Defaults, FireDAC.Stan.Param;

 Function DetectFMCFamily(Const Title, Provider : String) : String;
  Var
   t : String;
  Begin
   t      := UpperCase(Title + ' ' + Provider).Replace('-', '').Replace('_', '').Replace(' ', '');
   Result := '';
   If (Pos('A32', t) > 0) Or (Pos('FENIX', t) > 0) Or (Pos('FBW', t) > 0) Then
    Result := 'A320'
   Else If (Pos('777', t) > 0) Or (Pos('B77', t) > 0) Then
    Result := 'B777'
   Else If (Pos('737', t) > 0) Or (Pos('NG3', t) > 0) Or (Pos('B735', t) > 0) Then
    Result := 'B737';
  End;

 Function FMCTime(Const Text : String; Out Value : TDateTime) : Boolean;
  Var
   s : String;
   i : Integer;
  Begin
   // Recorder timestamps retain a weekday suffix; it is not part of ISO 8601.
   s := Text;
   i := Pos('_', s);
   If i > 0 Then
    SetLength(s, i - 1);
   Result := TryISO8601ToDate(s, Value, True);
  End;

 Destructor TFMCSnapshot.Destroy;
  Begin
   Screen.Free;
   Inherited;
  End;

 Constructor TFMCDeviceHistory.Create;
  Begin
   Inherited;
   Items := TObjectList<TFMCSnapshot>.Create(True);
  End;

 Destructor TFMCDeviceHistory.Destroy;
  Begin
   Items.Free;
   Inherited;
  End;

 Function TFMCDeviceHistory.AtTime(Time : TDateTime) : TFMCSnapshot;
  Var
   l : Integer;
   h : Integer;
   m : Integer;
  Begin
   Result := Nil;
   l      := 0;
   h      := Items.Count - 1;
   While l <= h Do
    Begin
     m := (l + h) Div 2;
     If Items[m].Time <= Time Then
      Begin
       Result := Items[m];
       l      := m + 1;
      End
     Else
      h := m - 1;
    End;
  End;

 Constructor TFMCHistory.Create;
  Begin
   Inherited;
   Devices := TObjectList<TFMCDeviceHistory>.Create(True);
  End;

 Destructor TFMCHistory.Destroy;
  Begin
   Devices.Free;
   Inherited;
  End;

 Procedure TFMCHistory.Load(Connection : TFDConnection; Trip : Integer);
  Var
   q         : TFDQuery;
   d         : TFMCDeviceHistory;
   Candidate : TFMCDeviceHistory;
   s         : TFMCSnapshot;
   Name      : String;
   Stamp     : TDateTime;
  Begin
   Devices.Clear;
   TripTitle := '';
   If (Connection = Nil) Or (Trip <= 0) Then
    Exit;
   q := TFDQuery.Create(Nil);
   Try
    q.Connection := Connection;
    q.Open('select title from trips where id=:t', [Trip]);
    If Not q.IsEmpty Then
     TripTitle := q.FieldByName('title').AsString;
    q.Close;
    q.Open('select * from trip_fmc_screens where trip=:t order by id', [Trip]);
    While Not q.Eof Do
     Begin
      If FMCTime(q.FieldByName('time_zulu').AsString, Stamp) Then
       Begin
        Name := q.FieldByName('provider').AsString + ' / ' + q.FieldByName('device').AsString;
        d    := Nil;
        For Candidate In Devices Do
         If Candidate.Name = Name Then
          Begin
           d := Candidate;
           Break;
          End;
        If d = Nil Then
         Begin
          d          := TFMCDeviceHistory.Create;
          d.Name     := Name;
          d.Provider := q.FieldByName('provider').AsString;
          d.Device   := q.FieldByName('device').AsString;
          Devices.Add(d);
         End;
        s := TFMCSnapshot.Create;
        d.Items.Add(s);
        s.Time                    := Stamp;
        s.ID                      := q.FieldByName('id').AsLargeInt;
        s.Screen                  := TFMCScreen.Create;
        s.Screen.Provider         := q.FieldByName('provider').AsString;
        s.Screen.Device           := q.FieldByName('device').AsString;
        s.Screen.Available        := q.FieldByName('available').AsInteger <> 0;
        s.Screen.PowerState       := q.FieldByName('powered').AsInteger;
        s.Screen.Title            := q.FieldByName('title').AsString;
        s.Screen.Lines.Text       := q.FieldByName('raw_text').AsString;
        s.Screen.StyleJSON        := q.FieldByName('style_json').AsString;
        s.Screen.AnnunciatorsJSON := q.FieldByName('annunciators_json').AsString;
       End;
      q.Next;
     End;
    For d In Devices Do
     d.Items.Sort(TComparer<TFMCSnapshot>.Construct(
     Function(Const a, b : TFMCSnapshot) : Integer
     Begin
     If a.Time < b.Time Then
     Result := -1
     Else If a.Time > b.Time Then
     Result := 1
     Else If a.ID < b.ID Then
     Result := -1
     Else If a.ID > b.ID Then
     Result := 1
     Else
     Result := 0;
     End));
   Finally
    q.Free;
   End;
  End;

End.
