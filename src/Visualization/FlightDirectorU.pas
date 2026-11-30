{$StackFrames On}
/// <summary>
/// Próbkuje i ujednolica stan wskaźnika Flight Director (FD) ze źródeł FlyByWire FMGC,
/// SimConnect, iFly SDK oraz Fenix na wspólny format odchyłek pochylenia i przechylenia.
/// </summary>
Unit FlightDirectorU;

Interface

 Uses
  FlightDatabaseU, AirbusDataU;

 Type
  /// <summary>
  /// Znormalizowany stan wskaźnika Flight Director dla pojedynczego punktu lotu.
  /// </summary>
  TFlightDirectorState = Record
   /// <summary>Czy wskaźnik Flight Director jest włączony (aktywny).</summary>
   Selected : Boolean;
   /// <summary>Czy w telemetrii znaleziono wiarygodną informację o włączeniu FD.</summary>
   SelectionKnown : Boolean;
   /// <summary>Czy odchyłka pochylenia <see cref="PitchError"/> jest ważna.</summary>
   PitchValid : Boolean;
   /// <summary>Czy odchyłka przechylenia <see cref="BankError"/> jest ważna.</summary>
   BankValid : Boolean;
   /// <summary>Odchyłka pochylenia w stopniach (dodatnia nakazuje podniesienie nosa).</summary>
   PitchError : Double; // Degrees: positive pitch error commands nose up; positive bank error commands right.
   /// <summary>Odchyłka przechylenia w stopniach (dodatnia nakazuje przechylenie w prawo).</summary>
   BankError : Double; // Degrees: positive pitch error commands nose up; positive bank error commands right.
   /// <summary>Nazwa źródła danych użytego do wyznaczenia stanu (np. <c>FBW FMGC</c> lub <c>SimConnect</c>).</summary>
   Source : String;
  End;

/// <summary>
/// Próbnik odczytujący stan Flight Director dla wskazanego punktu wykresu lotu.
/// </summary>
/// <threadsafety static="true" instance="false"/>

  TFlightDirectorSampler = Class
   Private
    fData  : TAirbusData;
    fState : TFlightDirectorState;
   Public
    /// <summary>
    /// Tworzy próbnik Flight Director i inicjalizuje wewnętrzny adapter danych.
    /// </summary>
    Constructor Create;
    /// <summary>
    /// Zwalnia wewnętrzny adapter danych.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Czyści bufor danych i resetuje stan <see cref="State"/> (ustawiając odchyłki na <c>NaN</c>).
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Odczytuje stan Flight Director dla podanego punktu wykresu lotu.
    /// </summary>
    /// <param name="Plot">Wykres lotu z telemetrią.</param>
    /// <param name="Index">Indeks próbki w <paramref name="Plot"/>.</param>
    /// <param name="PreferFBW">Jeśli <c>True</c>, preferuje natywne słowa ARINC z FMGC FlyByWire nad SimConnect.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer; PreferFBW : Boolean);
    /// <summary>
    /// Zwraca ostatnio odczytany stan Flight Director.
    /// </summary>
    /// <value>Rekord <see cref="TFlightDirectorState"/>.</value>
    Property State : TFlightDirectorState Read fState;
  End;

 Var
  /// <summary>Określa, czy krzyż Flight Director jest wyświetlany na PFD Boeinga 737 MAX.</summary>
  B38MFlightDirectorEnabled : Boolean = True;

Implementation

 Uses
  System.SysUtils, System.Math, InstrumentDataU, AirbusFMAU;

 Constructor TFlightDirectorSampler.Create;
  Begin
   Inherited;
   fData := TAirbusData.Create;
   Clear;
  End;

 Destructor TFlightDirectorSampler.Destroy;
  Begin
   fData.Free;
   Inherited;
  End;

 Procedure TFlightDirectorSampler.Clear;
  Begin
   fData.Clear;
   fState            := Default(TFlightDirectorState);
   fState.PitchError := NaN;
   fState.BankError  := NaN;
  End;

 Procedure TFlightDirectorSampler.SetPoint(Plot : TTripPlot; Index : Integer; PreferFBW : Boolean);
  Var
   p      : Double;
   b      : Double;
   Actual : Double;
   W1     : Double;
   W2     : Double;
   EIS    : Double;
   v      : Double;
   Prefix : String;
   Native : Boolean;

   Procedure Selection(Value : Double);
    Begin
     If InstrumentValid(Value) Then
      Begin
       fState.SelectionKnown := True;
       fState.Selected       := Value <> 0;
      End;
    End;

   Function Standard(Const Name : String) : Double;
    Begin
     Result := fData.Value(Name);
     // A real zero in the filtered channel must never select a different EX1 value.
     If Not InstrumentValid(Result) Then
      Result := fData.Value(Name + '_ex1');
    End;

  Begin
   fState            := Default(TFlightDirectorState);
   fState.PitchError := NaN;
   fState.BankError  := NaN;
   fData.SetPoint(Plot, Index);
   W1     := fData.FBW('A32NX_FMGC_1_DISCRETE_WORD_4');
   W2     := fData.FBW('A32NX_FMGC_2_DISCRETE_WORD_4');
   Native := PreferFBW And (InstrumentValid(W1) Or InstrumentValid(W2));
   If Native Then
    Begin
     fState.Source := 'FBW FMGC';
     W1            := DecodeAirbusARINC(W1);
     W2            := DecodeAirbusARINC(W2);
     EIS           := fData.ARINC('A32NX_FCU_LEFT_EIS_DISCRETE_WORD_2');
     If InstrumentValid(EIS) And (InstrumentValid(W1) Or InstrumentValid(W2)) Then
      Begin
       fState.SelectionKnown := True;
       fState.Selected       := (AirbusBit(W1, 13) Or AirbusBit(W2, 13)) And Not AirbusBit(EIS, 23);
      End;
     Prefix := 'A32NX_FMGC_1_';
     If Not AirbusBit(W1, 13) And AirbusBit(W2, 13) Then
      Prefix := 'A32NX_FMGC_2_';
     p       := fData.ARINC(Prefix + 'PITCH_FD_COMMAND');
     b       := fData.ARINC(Prefix + 'ROLL_FD_COMMAND');
     // FBW sends deviations, not attitude targets (AttitudeIndicatorFixed.tsx).
     If InstrumentValid(p) Then
      Begin
       fState.PitchError := p;
       fState.PitchValid := True;
      End;
     If InstrumentValid(b) Then
      Begin
       fState.BankError := -b;
       fState.BankValid := True;
      End;
     // Crossbars are not the TRK/FPA Flight Path Director symbol.
     v := fData.ARINC('A32NX_FCU_DISCRETE_WORD_1');
     If AirbusBit(v, 25) Then
      Begin
       fState.PitchValid := False;
       fState.BankValid  := False;
      End;
    End
   Else
    Begin
     fState.Source := 'SimConnect';
     Selection(fData.Value('autopilot_flight_director_active'));
     v := fData.Value('iFlySDK.FD_1_Switch_Status');
     If InstrumentValid(v) Then
      Selection(v);
     v := fData.Fenix('I_FCU_EFIS1_FD');
     If InstrumentValid(v) Then
      Selection(v);
     p      := Standard('autopilot_flight_director_pitch');
     b      := Standard('autopilot_flight_director_bank');
     Actual := fData.Value('plane_pitch_degrees');
     If InstrumentValid(p) And (Abs(p) <= Pi / 2) And InstrumentValid(Actual) And (Abs(Actual) <= 90) Then
      Begin
       fState.PitchError := RadToDeg(p) - Actual;
       fState.PitchValid := True;
      End;
     Actual := fData.Value('plane_bank_degrees');
     If InstrumentValid(b) And (Abs(b) <= Pi) And InstrumentValid(Actual) And (Abs(Actual) <= 180) Then
      Begin
       fState.BankError := RadToDeg(b) - Actual;
       fState.BankError := fState.BankError - 360 * Floor((fState.BankError + 180) / 360);
       fState.BankValid := True;
      End;
    End;
   If Not fState.Selected Or Not fState.SelectionKnown Then
    Begin
     fState.PitchValid := False;
     fState.BankValid  := False;
    End;
  End;

End.
