{$StackFrames On}
/// <summary>
/// Reprezentuje pojedynczą zdekodowaną próbkę telemetrii SimConnect wraz z dołączonymi
/// pakietami JSON dodatków (SDK samolotu, L-vary Airliner, GSX, FSHud) oraz nadpisaniami wartości.
/// </summary>
Unit FlightTelemetryU;

Interface

 Uses
  System.JSON, Winapi.Windows, System.SysUtils, System.DateUtils, System.Math, System.Generics.Collections,
  LocalizationU, TelemetryCatalogU;

 Type
  /// <summary>
  /// Pojedyncza próbka telemetrii lotu dekodowana ze struktury binarnej SimConnect.
  /// </summary>
  /// <remarks>
  /// Przechowuje tablice wartości liczbowych (<see cref="Numbers"/>) i tekstowych (<see cref="Texts"/>)
  /// indeksowane zgodnie z <see cref="TelemetryCatalogU.SimFields"/> oraz opcjonalne obiekty JSON
  /// pochodzące z kanałów pomocniczych. Wszystkie obiekty JSON są zwalniane w destruktorze oraz
  /// przy każdym ponownym wywołaniu <see cref="Decode"/>.
  /// </remarks>
  /// <threadsafety static="true" instance="false"/>
  TFlightSample = Class
   Private
    fIndex : TDictionary<String, Integer>;
   Public
    /// <summary>Dane specyficzne dla dodatku samolotu (SDK/L-vary/CDU), lub <c>nil</c>.</summary>
    AircraftData : TJSONObject;
    /// <summary>Mapa nadpisanych pól standardowych (<c>nazwa -&gt; źródło</c>), lub <c>nil</c>.</summary>
    DataSources : TJSONObject;
    /// <summary>Migawka wspólnych zmiennych L-var <c>AIRLINER_*</c>, lub <c>nil</c>.</summary>
    AirlinerData : TJSONObject;
    /// <summary>Migawka zmiennych GSX, lub <c>nil</c>.</summary>
    GSXData : TJSONObject;
    /// <summary>Migawka danych FSHud, lub <c>nil</c>.</summary>
    fSHudDataU : TJSONObject;
    /// <summary>Tablica wartości liczbowych pól SimConnect o długości <c>FieldCount</c>.</summary>
    Numbers : Array Of Double;
    /// <summary>Tablica wartości tekstowych pól SimConnect o długości <c>FieldCount</c>.</summary>
    Texts : Array Of String;
    /// <summary>
    /// Nadpisuje wartość liczbową wskazanego pola standardowego i zapisuje nazwę źródła w <see cref="DataSources"/>.
    /// </summary>
    /// <param name="Name">Kanoniczna nazwa pola z katalogu <see cref="TelemetryCatalogU.SimFields"/>.</param>
    /// <param name="Value">Nowa wartość liczbowa.</param>
    /// <param name="Source">Identyfikator źródła nadpisania (np. <c>PMDGNG3:MCP_IASMach</c>).</param>
    /// <exception cref="Exception">Zgłaszany, gdy <paramref name="Name"/> nie istnieje w katalogu pól.</exception>
    Procedure   OverrideNumber(Const Name : String; Value : Double; Const Source : String);
    /// <summary>Alokuje tablice pól i buduje indeks nazw dla szybkiego dostępu.</summary>
    Constructor Create;
    /// <summary>Zwalnia wszystkie dołączone obiekty JSON oraz indeks nazw.</summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Dekoduje surowy bufor binarny z SimConnect do tablic <see cref="Numbers"/> i <see cref="Texts"/>.
    /// </summary>
    /// <remarks>
    /// Zwalnia wcześniej dołączone obiekty JSON (<see cref="AircraftData"/>, <see cref="DataSources"/>,
    /// <see cref="AirlinerData"/>, <see cref="GSXData"/>, <see cref="fSHudDataU"/>).
    /// </remarks>
    /// <param name="p">Wskaźnik na początek bufora danych z SimConnect.</param>
    /// <param name="Size">Rozmiar bufora w bajtach (musi być &gt;= <c>PayloadSize</c>).</param>
    /// <exception cref="Exception">Zgłaszany, gdy bufor jest krótszy niż <c>PayloadSize</c>.</exception>
    Procedure   Decode(p : Pointer; Size : Integer);
    /// <summary>Zwraca wartość liczbową pola o podanej nazwie.</summary>
    /// <param name="Name">Nazwa pola w katalogu <c>SimFields</c>.</param>
    /// <returns>Wartość <c>Double</c> pola.</returns>
    /// <exception cref="Exception">Zgłaszany, gdy pole nie istnieje.</exception>
    Function    N(Const Name : String) : Double;
    /// <summary>Zwraca wartość tekstową pola o podanej nazwie.</summary>
    /// <param name="Name">Nazwa pola w katalogu <c>SimFields</c>.</param>
    /// <returns>Wartość tekstowa pola (UTF-16).</returns>
    /// <exception cref="Exception">Zgłaszany, gdy pole nie istnieje.</exception>
    Function    S(Const Name : String) : String;
    /// <summary>
    /// Formatuje czas symulatora (<c>time_zulu</c> lub <c>time_local</c>) jako ISO 8601 z sufiksem dnia tygodnia (<c>_N</c>).
    /// </summary>
    /// <param name="Prefix">Prefiks grupy pól czasu: <c>time_zulu</c> lub <c>time_local</c>.</param>
    /// <returns>Sformatowany znacznik czasu lub pusty napis przy nieprawidłowej dacie.</returns>
    Function    Time(Const Prefix : String) : String;
    /// <summary>Zwraca liczbę silników samolotu ograniczoną do zakresu 0..16.</summary>
    /// <returns>Liczba silników (<c>0</c>, gdy wartość jest niepoprawna lub <c>NaN</c>).</returns>
    Function    EngineCount : Integer;
    /// <summary>Sprawdza, czy przynajmniej jeden silnik ma aktywne spalanie (<c>eng_combustion[i] &lt;&gt; 0</c>).</summary>
    /// <returns><c>True</c>, jeśli co najmniej jeden silnik pracuje; inaczej <c>False</c>.</returns>
    Function    EngineRunning : Boolean;
  End;

Implementation

 Constructor TFlightSample.Create;
  Var
   i : Integer;
  Begin
   Inherited;
   fIndex := TDictionary<String, Integer>.Create;
   SetLength(Numbers, FieldCount);
   SetLength(Texts, FieldCount);
   For i       := 709 To FieldCount - 1 Do
    Numbers[i] := NaN;
   For i       := 0 To FieldCount - 1 Do
    fIndex.Add(SimFields[i].Name, i);
  End;

 Destructor TFlightSample.Destroy;
  Begin
   fSHudDataU.Free;
   GSXData.Free;
   AirlinerData.Free;
   AircraftData.Free;
   DataSources.Free;
   fIndex.Free;
   Inherited;
  End;

 Procedure TFlightSample.Decode(p : Pointer; Size : Integer);
  Var
   i : Integer;
   z : Integer;
   a : AnsiString;
  Begin
   FreeAndNil(fSHudDataU);
   FreeAndNil(GSXData);
   FreeAndNil(AirlinerData);
   FreeAndNil(AircraftData);
   FreeAndNil(DataSources);
   If Size < PayloadSize Then
    Raise Exception.Create(Tr('Truncated SimConnect telemetry'));
   For i := 0 To FieldCount - 1 Do
    If SimFields[i].DataType = 4 Then
     Move(PByte(NativeUInt(p) + NativeUInt(SimFields[i].Offset))^, Numbers[i], 8)
    Else
     Begin
      SetString(a, PAnsiChar(NativeUInt(p) + NativeUInt(SimFields[i].Offset)), SimFields[i].Size);
      z := Pos(#0, String(a));
      If z > 0 Then
       SetLength(a, z - 1);
      Texts[i] := UTF8ToString(UTF8String(a));
     End;
  End;

 Procedure TFlightSample.OverrideNumber(Const Name : String; Value : Double; Const Source : String);
  Var
   i : Integer;
  Begin
   If Not fIndex.TryGetValue(Name, i) Then
    Raise Exception.Create(Tr('Unknown SDK target ') + Name);
   Numbers[i] := Value;
   If DataSources = Nil Then
    DataSources := TJSONObject.Create;
   DataSources.RemovePair(Name).Free;
   DataSources.AddPair(Name, Source);
  End;

 Function TFlightSample.N(Const Name : String) : Double;
  Var
   i : Integer;
  Begin
   If Not fIndex.TryGetValue(Name, i) Then
    Raise Exception.Create(Tr('Unknown field ') + Name);
   Result := Numbers[i];
  End;

 Function TFlightSample.S(Const Name : String) : String;
  Var
   i : Integer;
  Begin
   If Not fIndex.TryGetValue(Name, i) Then
    Raise Exception.Create(Tr('Unknown field ') + Name);
   Result := Texts[i];
  End;

 Function TFlightSample.Time(Const Prefix : String) : String;
  Var
   DT      : TDateTime;
   Seconds : Double;
   Offset  : Double;
   Sign    : String;
   m       : Integer;
  Begin
   Seconds := N(Prefix + '.seconds');
   Offset  := 0;
   If Prefix = 'time_local' Then
    Offset := N(Prefix + '.offset');
   If Not TryEncodeDate(Trunc(N(Prefix + '.year')), Trunc(N(Prefix + '.month')), Trunc(N(Prefix + '.day')), DT) Then
    Exit('');
   DT   := DT + EnsureRange(Round(Seconds * 1000), Int64(0), Int64(86399999)) / 86400000;
   Sign := '+';
   If Offset > 0 Then
    Sign  := '-';
   m      := Abs(Trunc(Offset / 60));
   Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz', DT) + Sign + Format('%.2d:%.2d', [m Div 60, m Mod 60]) + '_' + IntToStr(Trunc(N(Prefix + '.weekday')));
  End;

 Function TFlightSample.EngineCount : Integer;
  Var
   v : Double;
  Begin
   v := N('number_of_engines');
   If IsNan(v) Or IsInfinite(v) Then
    Exit(0);
   Result := EnsureRange(Trunc(v), 0, 16);
  End;

 Function TFlightSample.EngineRunning : Boolean;
  Var
   i : Integer;
  Begin
   Result := False;
   For i  := 0 To EngineCount - 1 Do
    If N('eng_combustion[' + IntToStr(i) + ']') <> 0 Then
     Exit(True);
  End;

End.
