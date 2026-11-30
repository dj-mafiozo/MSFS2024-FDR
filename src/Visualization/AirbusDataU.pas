{$StackFrames On}
/// <summary>
/// Udostępnia adapter odczytu telemetrii samolotów rodziny Airbus (FlyByWire i Fenix)
/// oraz funkcje pomocnicze do dekodowania słów ARINC 429 i stron ECAM SD.
/// </summary>
Unit AirbusDataU;

Interface

 Uses
  System.SysUtils, System.Math, System.Generics.Collections, FlightDatabaseU;

 Type
  /// <summary>
  /// Wyliczenie stron wyświetlacza systemowego ECAM SD (System Display) samolotów Airbus.
  /// </summary>
  /// <seealso cref="AirbusPageName"/>
  /// <seealso cref="AirbusPageFromFBWDisplay"/>
  TAirbusSDPage = (aspENG, aspBLEED, aspPRESS, aspELEC, aspHYD, aspFUEL, aspAPU, aspCOND, aspDOOR, aspWHEEL, aspFCTL, aspSTS, aspCRUISE);

/// <summary>
/// Adapter zapewniający indeksowany dostęp do zmiennych telemetrycznych, zmiennych LVar
/// (FlyByWire i Fenix) oraz zdekodowanych słów ARINC 429 dla wybranego punktu lotu.
/// </summary>
/// <remarks>
/// Klasa utrzymuje wewnętrzny słownik nazw etykiet powiązany z rewizją <see cref="TPlotLabels"/>,
/// dzięki czemu wielokrotne odczyty dla tego samego wykresu nie wymagają przeszukiwania liniowego.
/// </remarks>
/// <threadsafety static="true" instance="false"/>

  TAirbusData = Class
   Private
    fPlot     : TTripPlot;
    fRevision : UInt64;
    fLabels   : TPlotLabels;
    fIndex    : Integer;
    fLookup   : TDictionary<String, Integer>;
   Public
    /// <summary>
    /// Tworzy instancję adaptera danych Airbus i inicjalizuje wewnętrzny słownik etykiet.
    /// </summary>
    Constructor Create;
    /// <summary>
    /// Zwalnia wewnętrzny słownik etykiet i zasoby obiektu.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Czyści bieżące powiązanie z wykresem lotu, indeksem próbki oraz mapą etykiet.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Ustawia bieżący wykres lotu i indeks próbki, z której będą odczytywane wartości.
    /// </summary>
    /// <param name="Plot">Wykres lotu zawierający serie telemetryczne; przekazanie <c>nil</c> czyści stan.</param>
    /// <param name="Index">Indeks punktu w <paramref name="Plot"/>; wartość spoza zakresu czyści stan.</param>
    /// <remarks>
    /// Słownik etykiet jest przebudowywany wyłącznie przy zmianie instancji <paramref name="Plot"/>,
    /// obiektu etykiet lub jego numeru rewizji.
    /// </remarks>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Odczytuje surową wartość liczbową zmiennej o podanej pełnej nazwie etykiety.
    /// </summary>
    /// <param name="Name">Pełna nazwa zmiennej w <see cref="TPlotLabels"/>.</param>
    /// <returns>Wartość zmiennej w bieżącym punkcie albo <c>NaN</c>, gdy zmienna nie istnieje lub brak danych.</returns>
    Function    Value(Const Name : String) : Double;
    /// <summary>
    /// Odczytuje wartość zmiennej LVar dodatku FlyByWire (z prefiksem <c>FBWLVar.</c>).
    /// </summary>
    /// <param name="Name">Nazwa zmiennej FBW bez prefiksu <c>FBWLVar.</c>.</param>
    /// <returns>Wartość zmiennej albo <c>NaN</c> w razie braku danych.</returns>
    Function    FBW(Const Name : String) : Double;
    /// <summary>
    /// Odczytuje wartość zmiennej LVar dodatku Fenix (z prefiksem <c>FenixLVar.</c>).
    /// </summary>
    /// <param name="Name">Nazwa zmiennej Fenix bez prefiksu <c>FenixLVar.</c>.</param>
    /// <returns>Wartość zmiennej albo <c>NaN</c> w razie braku danych.</returns>
    Function    Fenix(Const Name : String) : Double;
    /// <summary>
    /// Odczytuje zmienną FBW zakodowaną w formacie ARINC 429 i dekoduje jej ładunek zmiennoprzecinkowy.
    /// </summary>
    /// <param name="Name">Nazwa zmiennej FBW bez prefiksu <c>FBWLVar.</c>.</param>
    /// <returns>Zdekodowana wartość albo <c>NaN</c>, jeśli słowo jest nieprawidłowe lub ma niepoprawny status SSM.</returns>
    /// <seealso cref="DecodeAirbusARINC"/>
    Function    ARINC(Const Name : String) : Double;
    /// <summary>
    /// Odczytuje parametr hermetyzacji kabiny z aktywnego kontrolera CPC, trybu ręcznego lub standardowej telemetrii.
    /// </summary>
    /// <param name="Suffix">Sufiks nazwy zmiennej CPC (np. <c>CABIN_ALTITUDE</c>, <c>CABIN_VS</c>, <c>CABIN_DELTA_PRESSURE</c>).</param>
    /// <returns>Wartość parametru kabinowego albo <c>NaN</c> w razie braku ważnych danych.</returns>
    Function    Cabin(Const Suffix : String) : Double;
    /// <summary>
    /// Odczytuje parametr wskazanego silnika, preferując zmienne FBW i spadając do standardowej telemetrii.
    /// </summary>
    /// <param name="Name">Nazwa bazowa zmiennej silnikowej (np. <c>turb_eng_n1</c>, <c>turb_eng_n2</c>, <c>eng_exhaust_gas_temperature</c>).</param>
    /// <param name="Number">Numer silnika liczony od 1.</param>
    /// <returns>Wartość parametru silnika albo <c>NaN</c>, gdy brak danych.</returns>
    Function    Engine(Const Name : String; Number : Integer) : Double;
    /// <summary>
    /// Zwraca indeks strony ECAM SD zapisanej w telemetrii dla bieżącego punktu.
    /// </summary>
    /// <returns>Indeks odpowiadający wartości <see cref="TAirbusSDPage"/> lub <c>-1</c>, gdy strona nie jest dostępna.</returns>
    Function    RecordedPage : Integer;
    /// <summary>
    /// Zwraca etykietę opisującą źródło bieżącej zarejestrowanej strony ECAM SD.
    /// </summary>
    /// <returns>Nazwa źródła strony (np. <c>FBW SD PAGE TO DISPLAY</c>) lub <c>PAGE --</c>.</returns>
    Function    RecordedPageSource : String;
    /// <summary>
    /// Zwraca znacznik czasu ISO-8601 bieżącego punktu lotu.
    /// </summary>
    /// <returns>Tekstowy znacznik czasu punktu lub pusty napis, gdy brak wybranego wykresu.</returns>
    Function    Time : String;
    /// <summary>
    /// Zwraca znacznik czasu bieżącego punktu przeliczony na sekundy.
    /// </summary>
    /// <returns>Liczba sekund odpowiadająca <see cref="Time"/> albo <c>0</c>, gdy parsowanie ISO-8601 się nie powiedzie.</returns>
    Function    Seconds : Double;
    /// <summary>
    /// Sprawdza, czy bieżący wykres dotyczy samolotu dodatku Fenix.
    /// </summary>
    /// <returns><c>True</c>, jeśli tytuł samolotu w wykresie zawiera <c>FENIX</c>; w przeciwnym razie <c>False</c>.</returns>
    Function    IsFenix : Boolean;
  End;

/// <summary>
/// Dekoduje 34-bitową wartość słowa ARINC 429 zapisaną w liczbie <c>Double</c> (format FBW).
/// </summary>
/// <param name="Raw">Surowa wartość całkowita zawierająca 32-bitowy ładunek <c>Single</c> i 2-bitowy kod SSM w bitach 32–33.</param>
/// <returns>Zdekodowana wartość zmiennoprzecinkowa albo <c>NaN</c>, jeśli SSM jest różny od 3 (Normal Operation) lub dane są nieprawidłowe.</returns>

 Function DecodeAirbusARINC(Raw : Double) : Double;
 /// <summary>
 /// Zwraca czytelną nazwę strony wyświetlacza ECAM SD dla podanego indeksu.
 /// </summary>
 /// <param name="Page">Indeks strony odpowiadający <see cref="TAirbusSDPage"/>.</param>
 /// <returns>Skrócona nazwa strony (np. <c>ENG</c>, <c>DOOR/OXY</c>, <c>F/CTL</c>) lub <c>--</c> dla indeksu spoza zakresu.</returns>
 Function AirbusPageName(Page : Integer) : String;
 /// <summary>
 /// Mapuje numer strony z zmiennej wyświetlacza FBW (<c>A32NX_ECAM_SD_PAGE_TO_DISPLAY</c>) na indeks <see cref="TAirbusSDPage"/>.
 /// </summary>
 /// <param name="Value">Surowa wartość numeryczna strony odczytana z FBW (zakres 0–12).</param>
 /// <returns>Odpowiadający indeks <see cref="TAirbusSDPage"/> (z uwzględnieniem zamiany stron CRUISE i STS) albo <c>-1</c> dla wartości nieprawidłowej.</returns>
 Function AirbusPageFromFBWDisplay(Value : Double) : Integer;

Implementation

 Uses
  FenixCatalogU,
  InstrumentDataU, System.DateUtils;

 Function DecodeAirbusARINC(Raw : Double) : Double;
  Var
   Bits    : UInt64;
   Payload : Cardinal;
   v       : Single;
  Begin
   Result := NaN;
   If Not InstrumentValid(Raw) Or (Raw < 0) Or (Raw > 17179869183) Or (Raw <> Trunc(Raw)) Then
    Exit;
   Bits := UInt64(Trunc(Raw));
   If ((Bits Shr 32) And 3) <> 3 Then
    Exit;
   Payload := Cardinal(Bits And $FFFFFFFF);
   Move(Payload, v, SizeOf(v));
   If InstrumentValid(v) Then
    Result := v;
  End;

 Function AirbusPageName(Page : Integer) : String;
 { FLD+ }
  Const
   Names : Array [TAirbusSDPage] Of String =
    (
     'ENG',
     'BLEED',
     'PRESS',
     'ELEC',
     'HYD',
     'FUEL',
     'APU',
     'COND',
     'DOOR/OXY',
     'WHEEL',
     'F/CTL',
     'STS',
     'CRUISE'
    );
   { FLD- }
  Begin
   If (Page < 0) Or (Page > Ord(High(TAirbusSDPage))) Then
    Result := '--'
   Else
    Result := Names[TAirbusSDPage(Page)];
  End;

 Function AirbusPageFromFBWDisplay(Value : Double) : Integer;
  Begin
   Result := -1;
   If Not InstrumentValid(Value) Or (Value < 0) Or (Value > 12) Or (Value <> Trunc(Value)) Then
    Exit;
   Result := Trunc(Value);
   // PagesContainer.tsx: display enum 11=CRZ, 12=STS (selector enum differs).
   If Result = 11 Then
    Result := Ord(aspCRUISE)
   Else If Result = 12 Then
    Result := Ord(aspSTS);
  End;

 Constructor TAirbusData.Create;
  Begin
   Inherited;
   fLookup := TDictionary<String, Integer>.Create;
   Clear;
  End;

 Destructor TAirbusData.Destroy;
  Begin
   fLookup.Free;
   Inherited;
  End;

 Procedure TAirbusData.Clear;
  Begin
   fPlot     := Nil;
   fLabels   := Nil;
   fIndex    := -1;
   fRevision := 0;
   fLookup.Clear;
  End;

 Procedure TAirbusData.SetPoint(Plot : TTripPlot; Index : Integer);
  Var
   i : Integer;
  Begin
   If (Plot = Nil) Or (Index < 0) Or (Index >= Plot.Points.Count) Then
    Begin
     Clear;
     Exit;
    End;
   If (Plot <> fPlot) Or (Plot.Labels <> fLabels) Or (Plot.Labels.Revision <> fRevision) Then
    Begin
     fLookup.Clear;
     For i := 0 To Plot.Labels.Count - 1 Do
      fLookup.AddOrSetValue(Plot.Labels[i], i);
     fLabels   := Plot.Labels;
     fRevision := Plot.Labels.Revision;
    End;
   fPlot  := Plot;
   fIndex := Index;
  End;

 Function TAirbusData.Value(Const Name : String) : Double;
  Var
   k : Integer;
  Begin
   Result := NaN;
   If (fPlot <> Nil) And fLookup.TryGetValue(Name, k) Then
    If k < Length(fPlot.DisplayPoint(fIndex).Values) Then
     Result := fPlot.DisplayPoint(fIndex).Values[k];
  End;

 Function TAirbusData.FBW(Const Name : String) : Double;
  Begin
   Result := Value('FBWLVar.' + Name);
  End;

 Function TAirbusData.Fenix(Const Name : String) : Double;
  Begin
   Result := Value('FenixLVar.' + Name);
  End;

 Function TAirbusData.ARINC(Const Name : String) : Double;
  Begin
   Result := DecodeAirbusARINC(FBW(Name));
  End;

 Function TAirbusData.Cabin(Const Suffix : String) : Double;
  Var
   WordValue : Double;
   CPC       : Integer;
  Begin
   Result    := NaN;
   WordValue := ARINC('A32NX_PRESS_CPC_1_DISCRETE_WORD');
   If InstrumentValid(WordValue) Then
    Begin
     If (Trunc(WordValue) And (Int64(1) Shl 10)) <> 0 Then
      CPC := 1
     Else
      CPC   := 2;
     Result := ARINC('A32NX_PRESS_CPC_' + IntToStr(CPC) + '_' + Suffix);
     If Not InstrumentValid(Result) Then
      Result := FBW('A32NX_PRESS_MAN_' + Suffix);
    End;
   If Not InstrumentValid(Result) And (Suffix = 'CABIN_ALTITUDE') Then
    Result := Value('pressurization_cabin_altitude');
  End;

 Function TAirbusData.Engine(Const Name : String; Number : Integer) : Double;
  Begin
   Result := NaN;
   If Name = 'turb_eng_n1' Then
    Result := FBW('A32NX_ENGINE_N1:' + IntToStr(Number));
   If Name = 'turb_eng_n2' Then
    Result := FBW('A32NX_ENGINE_N2:' + IntToStr(Number));
   If Name = 'eng_exhaust_gas_temperature' Then
    Result := FBW('A32NX_ENGINE_EGT:' + IntToStr(Number));
   If Not InstrumentValid(Result) Then
    Result := Value(Name + ' #' + IntToStr(Number));
  End;

 Function TAirbusData.RecordedPage : Integer;
  Begin
   // Neither the FBW manual selector nor Fenix pushbutton lamps prove the displayed auto page.
   Result := AirbusPageFromFBWDisplay(FBW('A32NX_ECAM_SD_PAGE_TO_DISPLAY'));
  End;

 Function TAirbusData.RecordedPageSource : String;
  Begin
   If RecordedPage >= 0 Then
    Result := 'FBW SD PAGE TO DISPLAY'
   Else
    Result := 'PAGE --';
  End;

 Function TAirbusData.IsFenix : Boolean;
  Begin
   Result := (fPlot <> Nil) And (Pos('FENIX', UpperCase(fPlot.AircraftTitle)) > 0);
  End;

 Function TAirbusData.Time : String;
  Begin
   Result := '';
   If fPlot <> Nil Then
    Result := fPlot.DisplayPoint(fIndex).Time;
  End;

 Function TAirbusData.Seconds : Double;
  Var
   d : TDateTime;
  Begin
   Result := 0;
   If TryISO8601ToDate(Time, d, True) Then
    Result := d * 86400;
  End;

End.
