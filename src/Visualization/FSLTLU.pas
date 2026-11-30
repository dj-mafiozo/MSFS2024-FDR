/// <summary>
/// Zapewnia indeksowanie zainstalowanych modeli AI (FSLTL, AIG i domyślnych) z katalogów Community
/// oraz dopasowywanie modeli i profili animacji dla odtwarzania Ghost Replay.
/// </summary>
Unit FSLTLU;

Interface

 Uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Generics.Collections;

 Type
  /// <summary>
  /// Źródło (dostawca) modelu AI wykrytego w pakietach symulatora.
  /// </summary>
  TAIModelProvider = (ampDefault, ampAIG, ampFSLTL);

/// <summary>
/// Wpis profilu modelu FSLTL określający prefiks tytułu, kod ICAO oraz obsługiwane zmienne animacji.
/// </summary>

  TFSLTLProfile = Record
   /// <summary>Prefiks tytułu modelu FSLTL (porównywany bez rozróżniania wielkości liter).</summary>
   Prefix : String;
   /// <summary>Kod ICAO typu samolotu przypisany do profilu.</summary>
   ICAO : String;
   /// <summary>Lista nazw zmiennych SimVar obsługiwanych przez model, rozdzielona znakiem <c>|</c>.</summary>
   Inputs : String;
  End;

/// <summary>
/// Metadane pojedynczego modelu samolotu AI odczytane z plików <c>aircraft.cfg</c>.
/// </summary>

  TAIModelInfo = Record
   /// <summary>Pełny tytuł wariantu (<c>title</c>) używany w SimConnect.</summary>
   Title : String;
   /// <summary>Nazwa malowania (livery).</summary>
   Livery : String;
   /// <summary>Kod ICAO typu samolotu.</summary>
   ICAO : String;
   /// <summary>Kod lub nazwa linii lotniczej.</summary>
   Airline : String;
   /// <summary>Znaki rejestracyjne malowania.</summary>
   Registration : String;
   /// <summary>Nazwa wariantu (<c>ui_variation</c>).</summary>
   Variation : String;
   /// <summary>Nazwa modelu bazowego.</summary>
   Model : String;
   /// <summary>Rozpoznany dostawca modelu (<see cref="TAIModelProvider"/>).</summary>
   Provider : TAIModelProvider;
  End;

/// <summary>
/// Wątek skanujący w tle pakiety MSFS w celu zbudowania inwentarza dostępnych modeli AI.
/// </summary>

  TAIModelInventory = Class(TThread)
   Private
    fLocal   : String;
    fRoaming : String;
    fModels  : TArray<TAIModelInfo>;
    fError   : String;
   Protected
    /// <summary>Wyszukuje katalogi Community i wywołuje <see cref="ReadAIModels"/>.</summary>
    Procedure Execute; Override;
   Public
    /// <summary>
    /// Tworzy i uruchamia wątek skanowania modeli AI dla podanych ścieżek danych użytkownika.
    /// </summary>
    /// <param name="LocalData">Ścieżka katalogu LocalAppData.</param>
    /// <param name="RoamingData">Ścieżka katalogu RoamingAppData.</param>
    Constructor Create(Const LocalData, RoamingData : String);
    /// <summary>
    /// Kończy pracę wątku i oczekuje na jego zatrzymanie.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Zwraca kopię tablicy wykrytych modeli AI po zakończeniu skanowania.
    /// </summary>
    /// <returns>Tablica rekordów <see cref="TAIModelInfo"/>.</returns>
    Function    Models : TArray<TAIModelInfo>;
    /// <summary>Komunikat błędu, jeśli skanowanie napotkało wyjątek; w przeciwnym razie pusty napis.</summary>
    /// <value>Tekst błędu lub pusty ciąg.</value>
    Property Error : String Read fError;
  End;

/// <summary>
/// Wyszukuje najlepszy (najdłuższy dopasowany prefiks) profil FSLTL dla podanego tytułu modelu.
/// </summary>
/// <param name="Title">Tytuł samolotu w symulatorze.</param>
/// <returns>Indeks w tablicy profili FSLTL albo <c>-1</c>, jeśli tytuł nie pasuje do żadnego profilu.</returns>

 Function FSLTLProfileIndex(Const Title : String) : Integer;
 /// <summary>
 /// Sprawdza, czy model FSLTL o podanym tytule wykorzystuje wskazaną zmienną SimVar do animacji.
 /// </summary>
 /// <param name="Title">Tytuł modelu samolotu.</param>
 /// <param name="SimVar">Nazwa zmiennej SimVar (z opcjonalnym indeksem po dwukropku).</param>
 /// <returns><c>True</c>, jeśli profil FSLTL deklaruje obsługę tej zmiennej; w przeciwnym razie <c>False</c>.</returns>
 Function FSLTLUses(Const Title, SimVar : String) : Boolean;
 /// <summary>
 /// Oblicza punktację dopasowania modelu AI do nagranego samolotu na podstawie ICAO, linii, rejestracji i tytułu.
 /// </summary>
 /// <param name="Model">Kandydat z inwentarza modeli AI.</param>
 /// <param name="ICAO">Kod ICAO nagranego samolotu.</param>
 /// <param name="Airline">Linia lotnicza nagranego lotu.</param>
 /// <param name="Registration">Rejestracja nagranego samolotu.</param>
 /// <param name="AircraftTitle">Pełny tytuł nagranego samolotu.</param>
 /// <returns>Wynik punktowy dopasowania (wyższa wartość oznacza lepsze dopasowanie).</returns>
 Function AIModelMatchScore(Const Model : TAIModelInfo; Const ICAO, Airline, Registration, AircraftTitle : String) : Integer;
 /// <summary>
 /// Skanuje wskazane katalogi Community i wczytuje listę wszystkich modeli AI z plików <c>aircraft.cfg</c>.
 /// </summary>
 /// <param name="Communities">Tablica ścieżek do katalogów Community symulatora.</param>
 /// <returns>Tablica odnalezionych modeli <see cref="TAIModelInfo"/>.</returns>
 Function ReadAIModels(Const Communities : TArray<String>) : TArray<TAIModelInfo>;

Implementation

 Uses
  System.IOUtils, System.IniFiles, System.StrUtils, System.Math, SimulatorPackagesU, AppLogU;

 Const
  {$I FSLTLProfiles.inc}
  Function FSLTLProfileIndex(Const Title : String) : Integer;

 Var
  i    : Integer;
  Best : Integer;
  t    : String;

Begin
 t      := UpperCase(Title);
 Result := -1;
 Best   := 0;
 For i  := 0 To High(FSLTLProfiles) Do
  If StartsText(FSLTLProfiles[i].Prefix, t) And (Length(FSLTLProfiles[i].Prefix) > Best) Then
   Begin
    Result := i;
    Best   := Length(FSLTLProfiles[i].Prefix);
   End;
End;

 Function FSLTLUses(Const Title, SimVar : String) : Boolean;
  Var
   i     : Integer;
   s     : String;
   Name  : String;
   Base  : String;
   Input : String;
  Begin
   Result := False;
   i      := FSLTLProfileIndex(Title);
   If i < 0 Then
    Exit;
   Name := UpperCase(SimVar);
   Base := Name.Split([':'])[0];
   For Input In FSLTLProfiles[i].Inputs.Split(['|']) Do
    Begin
     s := Input;
     If (s = Name) Or ((Pos('#', s) > 0) And StartsText(Base + ':', s)) Then
      Exit(True);
    End;
  End;

 Function Clean(Const s : String) : String;
  Var
   i      : Integer;
   Quoted : Boolean;
  Begin
   Result := Trim(s);
   Quoted := False;
   For i  := 1 To Length(Result) Do
    Begin
     If Result[i] = '"' Then
      Quoted := Not Quoted;
     If (Result[i] = ';') And Not Quoted Then
      Begin
       Result := Trim(Copy(Result, 1, i - 1));
       Break;
      End;
    End;
   If (Length(Result) >= 2) And (Result[1] = '"') And (Result[Length(Result)] = '"')Then
    Result := Copy(Result, 2, Length(Result) - 2);
  End;

 Function GeneralValue(Const FileName, Key : String; Depth : Integer = 0) : String;
  Var
   Ini  : TMemIniFile;
   Base : String;
  Begin
   Result := '';
   If (Depth > 4) Or Not FileExists(FileName) Then
    Exit;
   Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
   Try
    Result := Clean(Ini.ReadString('GENERAL', Key, ''));
    If Result = '' Then
     Begin
      Base := Clean(Ini.ReadString('VARIATION', 'base_container', ''));
      If Base <> '' Then
       Result := GeneralValue(TPath.GetFullPath(TPath.Combine(ExtractFileDir(FileName), Base + '\aircraft.cfg')), Key, Depth + 1);
     End;
   Finally
    Ini.Free;
   End;
  End;

 Function ReadAIModels(Const Communities : TArray<String>) : TArray<TAIModelInfo>;
  Var
   List         : TList<TAIModelInfo>;
   Community    : String;
   PackageDir   : String;
   AircraftDir  : String;
   Cfg          : String;
   Title        : String;
   ProviderName : String;
   TypeCode     : String;
   Ini          : TMemIniFile;
   Sections     : TStringList;
   Section      : String;
   m            : TAIModelInfo;
  Begin
   List     := TList<TAIModelInfo>.Create;
   Sections := TStringList.Create;
   Try
    For Community In Communities Do
     If DirectoryExists(Community) Then
      For PackageDir In TDirectory.GetDirectories(Community, '*', TSearchOption.soTopDirectoryOnly) Do
       Begin
        ProviderName := LowerCase(ExtractFileName(PackageDir));
        If (Pos('fsltl', ProviderName) = 0) And (Pos('aig', ProviderName) = 0) Then
         Continue;
        AircraftDir := TPath.Combine(PackageDir, 'SimObjects\Airplanes');
        If Not DirectoryExists(AircraftDir) Then
         Continue;
        For AircraftDir In TDirectory.GetDirectories(AircraftDir, '*', TSearchOption.soTopDirectoryOnly) Do
         Begin
          Cfg := TPath.Combine(AircraftDir, 'aircraft.cfg');
          If Not FileExists(Cfg) Then
           Continue;
          Ini := TMemIniFile.Create(Cfg, TEncoding.UTF8);
          Try
           TypeCode := UpperCase(GeneralValue(Cfg, 'icao_type_designator'));
           Sections.Clear;
           Ini.ReadSections(Sections);
           For Section In Sections Do
            If StartsText('FLTSIM.', Section) Then
             Begin
              Title := Clean(Ini.ReadString(Section, 'title', ''));
              If Title = '' Then
               Continue;
              m       := Default(TAIModelInfo);
              m.Title := Title;
              If (Pos('fsltl', ProviderName) > 0) Or StartsText('FSLTL_', Title) Then
               m.Provider := ampFSLTL
              Else
               m.Provider    := ampAIG;
              m.ICAO         := TypeCode;
              m.Airline      := UpperCase(Clean(Ini.ReadString(Section, 'icao_airline', Ini.ReadString(Section, 'atc_parking_codes', ''))));
              m.Registration := UpperCase(Clean(Ini.ReadString(Section, 'atc_id', '')));
              m.Livery       := Clean(Ini.ReadString(Section, 'ui_variation', ''));
              m.Variation    := Clean(Ini.ReadString(Section, 'atc_airline', ''));
              m.Model        := Clean(Ini.ReadString(Section, 'model', ''));
              List.Add(m);
             End;
          Finally
           Ini.Free;
          End;
         End;
       End;
    Result := List.ToArray;
   Finally
    Sections.Free;
    List.Free;
   End;
  End;

 Function AIModelMatchScore(Const Model : TAIModelInfo; Const ICAO, Airline, Registration, AircraftTitle : String) : Integer;
  Var
   Exact    : Boolean;
   TypeCode : String;
   Target   : String;
   Title    : String;
   Carrier  : String;
   Tail     : String;
  Begin
   Result   := -1;
   TypeCode := UpperCase(Model.ICAO);
   Target   := UpperCase(ICAO);
   Title    := UpperCase(Model.Title + ' ' + Model.Livery + ' ' + Model.Variation);
   Exact    := (TypeCode <> '') And (TypeCode = Target);
   If Exact Then
    Result := 50000
   Else If ((Target = 'B38M') And (TypeCode = 'B738')) Or ((Target = 'A320') And (TypeCode = 'A20N')) Or ((Target = 'A321') And (TypeCode = 'A21N')) Then
    Result := 20000
   Else
    Exit;
   Carrier := UpperCase(Airline);
   Tail    := UpperCase(Registration);
   If (Tail <> '') And ((SameText(Tail, Model.Registration)) Or (Pos(Tail, Title) > 0)) Then
    Inc(Result, 9000);
   If (Model.Airline <> '') And (Model.Airline <> 'ZZZZ') And (Pos(' ' + UpperCase(Model.Airline) + ' ', ' ' + UpperCase(AircraftTitle) + ' ') > 0) Then
    Inc(Result, 5000);
   If (Carrier <> '') And ((SameText(Carrier, Model.Airline)) Or ((Model.Airline = '') And (Pos(Carrier, Title) > 0)) Or ((Length(Carrier) >= 3) And SameText(Copy(Carrier, 1, 3), Model.Airline))) Then
    Inc(Result, 5000);
   If (Model.Livery <> '') And (Pos(UpperCase(Model.Livery), UpperCase(AircraftTitle)) > 0)Then
    Inc(Result, 3000);
   If Pos('-STUB', Title) > 0 Then
    Dec(Result, 2000);
   If Model.Provider = ampFSLTL Then
    Inc(Result, 300)
   Else If Model.Provider = ampAIG Then
    Inc(Result, 200);
  End;

 Constructor TAIModelInventory.Create(Const LocalData, RoamingData : String);
  Begin
   Inherited Create(True);
   FreeOnTerminate := False;
   fLocal          := LocalData;
   fRoaming        := RoamingData;
  End;

 Destructor TAIModelInventory.Destroy;
  Begin
   Terminate;
   If Suspended Then
    Start;
   WaitFor;
   Inherited;
  End;

 Procedure TAIModelInventory.Execute;
  Begin
   Try
    If Not Terminated Then
     fModels := ReadAIModels(SimulatorCommunityDirectories(fLocal, fRoaming));
   Except
    On E : Exception Do
     Begin
      fError := E.Message;
      Log(1, 'AI model inventory: ' + fError);
     End;
   End;
  End;

 Function TAIModelInventory.Models : TArray<TAIModelInfo>;
  Begin
   WaitFor;
   Result := fModels;
  End;

End.
