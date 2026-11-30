{$StackFrames On}
/// <summary>
/// Zarządza odtwarzaniem czasowym nagranego lotu (play/pause/stop/seek/skip/prędkość)
/// oraz interpolacją punktu wyświetlanego między sąsiednimi próbkami wykresu.
/// </summary>
Unit PlaybackU;

Interface

 Uses
  FlightDatabaseU;

/// <summary>
/// Tablica obsługiwanych mnożników prędkości odtwarzania od 0,125x do 16x.
/// </summary>
{ FLD+ }

 Const
  PlaybackRates : Array [0..8] Of Double =
   (
    0.125,
    0.25,
    0.5,
    0.75,
    1,
    2,
    4,
    8,
    16
   );
{ FLD- }

 Type
  /// <summary>
  /// Kontroler odtwarzania linii czasu lotu generujący zinterpolowany punkt wyświetlania
  /// w <see cref="TTripPlot"/> dla zadanego zegara monotonicznego.
  /// </summary>
  TPlayback = Class
   Private
    fKinds   : TArray<Integer>;
    fTimes   : TArray<Double>;
    fTime    : Double;
    fIndex   : Integer;
    fRate    : Integer;
    fTick    : UInt64;
    fPlaying : Boolean;
    Procedure Locate;
    Function  GetCount : Integer;
   Public
    /// <summary>
    /// Tworzy kontroler odtwarzania z domyślną prędkością 1x (<c>RateIndex = 4</c>).
    /// </summary>
    Constructor Create;
    /// <summary>
    /// Wiąże kontroler z wykresem lotu, klasyfikuje kanały interpolacji i buduje oś czasu próbek.
    /// </summary>
    /// <param name="Plot">Wykres lotu do odtwarzania lub <c>nil</c>, aby odpiąć dane.</param>
    Procedure   Bind(Plot : TTripPlot);
    /// <summary>
    /// Wyznacza i zapisuje w <paramref name="Plot"/> zinterpolowany punkt wyświetlania dla bieżącego <see cref="Time"/>.
    /// </summary>
    /// <param name="Plot">Powiązany wykres lotu.</param>
    Procedure   Present(Plot : TTripPlot);
    /// <summary>
    /// Rozpoczyna lub wznawia odtwarzanie od bieżącej pozycji.
    /// </summary>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Play(Now : UInt64);
    /// <summary>
    /// Wstrzymuje odtwarzanie, aktualizując wcześniej pozycję do chwili <paramref name="Now"/>.
    /// </summary>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Pause(Now : UInt64);
    /// <summary>
    /// Przesuwa czas odtwarzania zgodnie z upływem zegara i aktualną prędkością, zatrzymując na końcu lotu.
    /// </summary>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Advance(Now : UInt64);
    /// <summary>
    /// Przestawia odtwarzanie na wskazany indeks próbki.
    /// </summary>
    /// <param name="Index">Docelowy indeks próbki (ograniczany do zakresu tablicy).</param>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Seek(Index : Integer; Now : UInt64);
    /// <summary>
    /// Przesuwa bieżący czas odtwarzania o zadaną liczbę sekund (dodatnią lub ujemną).
    /// </summary>
    /// <param name="Seconds">Przesunięcie w sekundach.</param>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Skip(Seconds : Double; Now : UInt64);
    /// <summary>
    /// Ustawia indeks prędkości odtwarzania z tablicy <see cref="PlaybackRates"/>.
    /// </summary>
    /// <param name="Index">Indeks w <see cref="PlaybackRates"/>.</param>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   SetRate(Index : Integer; Now : UInt64);
    /// <summary>
    /// Zatrzymuje odtwarzanie i cofa pozycję na początek lotu.
    /// </summary>
    /// <param name="Now">Bieżący znacznik zegara monotonicznego w milisekundach.</param>
    Procedure   Stop(Now : UInt64);
    /// <summary>
    /// Zwraca tekstową etykietę bieżącej prędkości odtwarzania (np. <c>1x</c>, <c>0.5x</c>).
    /// </summary>
    /// <returns>Etykieta mnożnika prędkości.</returns>
    Function    RateCaption : String;
    /// <summary>Bieżący indeks próbki odpowiadający czasowi <see cref="Time"/>.</summary>
    /// <value>Indeks próbki liczony od 0.</value>
    Property Position : Integer Read fIndex;
    /// <summary>Bieżący czas odtwarzania w sekundach od początku lotu.</summary>
    /// <value>Czas w sekundach.</value>
    Property Time : Double Read fTime;
    /// <summary>Czy odtwarzanie jest aktualnie aktywne.</summary>
    /// <value><c>True</c> podczas odtwarzania; <c>False</c> w pauzie lub po zatrzymaniu.</value>
    Property Playing : Boolean Read fPlaying;
    /// <summary>Indeks bieżącej prędkości w tablicy <see cref="PlaybackRates"/>.</summary>
    /// <value>Wartość z zakresu <c>0..High(PlaybackRates)</c>.</value>
    Property RateIndex : Integer Read fRate;
    /// <summary>Całkowita liczba próbek w powiązanym wykresie lotu.</summary>
    /// <value>Liczba próbek.</value>
    Property Count : Integer Read GetCount;
  End;

Implementation

 Uses
  System.SysUtils, System.Math, System.DateUtils, TelemetryCatalogU;

 Constructor TPlayback.Create;
  Begin
   Inherited;
   fRate := 4;
  End;

 Function TPlayback.GetCount : Integer;
  Begin
   Result := Length(fTimes);
  End;

 Procedure TPlayback.Bind(Plot : TTripPlot);
  Var
   i    : Integer;
   j    : Integer;
   k    : Integer;
   f    : Integer;
   d    : Double;
   Step : Double;
   n    : String;
   u    : String;
  Begin
   fPlaying := False;
   fTime    := 0;
   fIndex   := 0;
   fRate    := 4;
   fTimes   := Nil;
   fKinds   := Nil;
   If Plot = Nil Then
    Exit;
   Plot.ClearDisplayPoint;
   SetLength(fKinds, Plot.Labels.Count);
   For i := 0 To Plot.Labels.Count - 1 Do
    Begin
     n     := Plot.Labels[i];
     f     := -1;
     For j := 0 To High(NumericColumns) Do
      If NumericColumns[j].Name = n Then
       Begin
        f := NumericColumns[j].FieldIndex;
        Break;
       End;
     k := Pos(' #', n);
     If k > 0 Then
      For j := 0 To High(EngineColumns) Do
       If EngineColumns[j].Name = Copy(n, 1, k - 1) Then
        Begin
         f := EngineColumns[j].FieldIndex;
         Break;
        End;
     If f < 0 Then
      Continue;
     u := LowerCase(SimFields[f].Units);
     If (u <> 'bool') And (u <> 'enum') And (u <> 'flags') And (u <> 'mask') And (u <> 'number') And (u <> 'seconds') And (u <> 'hours') And (u <> 'mhz') And (u <> 'khz') Then
      fKinds[i] := 1;
     If (Pos('heading', n) > 0) Or (n = 'ambient_wind_direction') Then
      If u = 'radians' Then
       fKinds[i] := 3
      Else If u = 'degrees' Then
       fKinds[i] := 2;
     If n = 'plane_bank_degrees' Then
      fKinds[i] := 4;
     If (Pos('autopilot_', n) = 1) And (Pos('flight_director_pitch', n) = 0) And (Pos('flight_director_bank', n) = 0) Then
      fKinds[i] := 0;
    End;
   SetLength(fTimes, Plot.Points.Count);
   Step  := Max(1, Plot.SamplingIntervalMS) / 1000;
   For i := 1 To High(fTimes) Do
    Begin
     d := Plot.Points[i].Seconds - Plot.Points[i - 1].Seconds;
     If IsNan(d) Or IsInfinite(d) Or (d <= 0) Then
      d        := Step;
     fTimes[i] := fTimes[i - 1] + d;
    End;
  End;

 Procedure TPlayback.Present(Plot : TTripPlot);
  Var
   a        : TPlotPoint;
   b        : TPlotPoint;
   p        : TPlotPoint;
   i        : Integer;
   Fraction : Double;
   Delta    : Double;
   Period   : Double;
   d        : Double;
   TA       : TDateTime;
   TB       : TDateTime;
   s        : String;
   k        : Integer;

   Function Stamp(Const Text : String; Out Value : TDateTime) : Boolean;
    Begin
     s := Text;
     k := Pos('_', s);
     If k > 0 Then
      SetLength(s, k - 1);
     Result := TryISO8601ToDate(s, Value, True);
    End;

   Function Blend(x, y : Double; Cycle : Double = 0) : Double;
    Var
     v : Double;
    Begin
     Result := x;
     If IsNan(x) Or IsInfinite(x) Or IsNan(y) Or IsInfinite(y) Then
      Exit;
     v := y - x;
     If Cycle > 0 Then
      v     := v - Floor((v + Cycle / 2) / Cycle) * Cycle;
     Result := x + v * Fraction;
     If Cycle > 0 Then
      Result := Result - Floor(Result / Cycle) * Cycle;
    End;

  Begin
   If (Plot = Nil) Or (Count <> Plot.Points.Count) Or (Count = 0) Then
    Exit;
   a := Plot.Points[fIndex];
   p := a;
   If fIndex < Count - 1 Then
    Begin
     b         := Plot.Points[fIndex + 1];
     Delta     := fTimes[fIndex + 1] - fTimes[fIndex];
     Fraction  := EnsureRange((fTime - fTimes[fIndex]) / Delta, 0.0, 1.0);
     p.Seconds := a.Seconds + (b.Seconds - a.Seconds) * Fraction;
     If Stamp(a.Time, TA) And Stamp(b.Time, TB) And (TB > TA) Then
      p.Time := DateToISO8601(TA + (TB - TA) * Fraction, True);
     // Do not invent motion across missing recording segments.
     d := b.Seconds - a.Seconds;
     If Not b.BreakBefore And (a.GroupID = b.GroupID) And (d > 0) And (d <= Max(2.0, Plot.SamplingIntervalMS / 1000 * 4)) Then
      Begin
       p.Lat := Blend(a.Lat, b.Lat);
       p.Lon := Blend(a.Lon, b.Lon, 360);
       If p.Lon > 180 Then
        p.Lon   := p.Lon - 360;
       p.Values := Copy(a.Values);
       For i    := 0 To Min(High(p.Values), Min(High(b.Values), High(fKinds))) Do
        If fKinds[i] > 0 Then
         Begin
          Period := 0;
          If (fKinds[i] = 2) Or (fKinds[i] = 4) Then
           Period := 360
          Else If fKinds[i] = 3 Then
           Period     := 2 * Pi;
          p.Values[i] := Blend(a.Values[i], b.Values[i], Period);
          If (fKinds[i] = 4) And (p.Values[i] > 180) Then
           p.Values[i] := p.Values[i] - 360;
         End;
      End;
    End;
   Plot.SetDisplayPoint(fIndex, p);
  End;

 Procedure TPlayback.Locate;
  Var
   l : Integer;
   r : Integer;
   m : Integer;
  Begin
   If Count = 0 Then
    Begin
     fIndex := 0;
     Exit;
    End;
   fTime := EnsureRange(fTime, 0.0, fTimes[High(fTimes)]);
   l     := 0;
   r     := High(fTimes);
   While l < r Do
    Begin
     m := (l + r + 1) Div 2;
     If fTimes[m] <= fTime Then
      l := m
     Else
      r := m - 1;
    End;
   fIndex := l;
  End;

 Procedure TPlayback.Advance(Now : UInt64);
  Begin
   If Not fPlaying Then
    Exit;
   If Now >= fTick Then
    fTime := fTime + (Now - fTick) * PlaybackRates[fRate] / 1000;
   fTick  := Now;
   Locate;
   If fIndex = High(fTimes) Then
    fPlaying := False;
  End;

 Procedure TPlayback.Play(Now : UInt64);
  Begin
   If Count < 2 Then
    Exit;
   If fIndex = High(fTimes) Then
    Begin
     fTime  := 0;
     fIndex := 0;
    End;
   fTick    := Now;
   fPlaying := True;
  End;

 Procedure TPlayback.Pause(Now : UInt64);
  Begin
   Advance(Now);
   fPlaying := False;
  End;

 Procedure TPlayback.Seek(Index : Integer; Now : UInt64);
  Begin
   If Count = 0 Then
    Exit;
   fIndex := EnsureRange(Index, 0, High(fTimes));
   fTime  := fTimes[fIndex];
   fTick  := Now;
   If fIndex = High(fTimes) Then
    fPlaying := False;
  End;

 Procedure TPlayback.Skip(Seconds : Double; Now : UInt64);
  Begin
   If Count = 0 Then
    Exit;
   Advance(Now);
   fTime := fTime + Seconds;
   Locate;
   fTick := Now;
   If fIndex = High(fTimes) Then
    fPlaying := False;
  End;

 Procedure TPlayback.SetRate(Index : Integer; Now : UInt64);
  Begin
   Advance(Now);
   fRate := EnsureRange(Index, 0, High(PlaybackRates));
   fTick := Now;
  End;

 Procedure TPlayback.Stop(Now : UInt64);
  Begin
   fPlaying := False;
   fRate    := 4;
   Seek(0, Now);
  End;

 Function TPlayback.RateCaption : String;
  Var
   f : TFormatSettings;
  Begin
   f                  := TFormatSettings.Create;
   f.DecimalSeparator := '.';
   Result             := FormatFloat('0.###', PlaybackRates[fRate], f) + 'x';
  End;

End.
