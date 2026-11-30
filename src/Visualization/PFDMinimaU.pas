/// <summary>
/// Odczytuje i renderuje minima podejścia (BARO MDA/DA, RADIO DH, NO DH) na taśmie wysokości PFD
/// zgodnie z protokołem ARINC 429 FlyByWire.
/// </summary>
Unit PFDMinimaU;

// FBW channel meanings and NO DH bit follow the official FMA.tsx (GPL-3.0).
// Copyright(c) FlyByWire Simulations. See support/fbw/minima.md.

Interface

 Uses
  AirbusDataU, System.Types, Vcl.Graphics;

 Type
  /// <summary>
  /// Rodzaj aktywnego minimum podejścia na PFD.
  /// </summary>
  TMinimumKind = (mkNone, mkBaro, mkRadio, mkNoDH);

/// <summary>
/// Stan minimum podejścia odczytany z awioniki.
/// </summary>

  TPFDMinimum = Record
   /// <summary>Rodzaj minimum (<see cref="TMinimumKind"/>).</summary>
   Kind : TMinimumKind;
   /// <summary>Wartość minimum w stopach (MSL dla <c>mkBaro</c>, AGL/RA dla <c>mkRadio</c>) lub <c>NaN</c>.</summary>
   Feet : Double;
  End;

/// <summary>
/// Odczytuje minimum podejścia (BARO, RADIO lub NO DH) z kanałów FM1/FM2 FlyByWire.
/// </summary>
/// <param name="Data">Adapter danych <see cref="TAirbusData"/> dla bieżącego punktu.</param>
/// <returns>Rekord <see cref="TPFDMinimum"/> z rodzajem i wartością minimum w stopach.</returns>

 Function ReadFBWMinimum(Data : TAirbusData) : TPFDMinimum;
 /// <summary>
 /// Oblicza pionową współrzędną Y znacznika minimum na taśmie wysokości PFD.
 /// </summary>
 /// <param name="m">Aktywne minimum podejścia.</param>
 /// <param name="Altitude">Bieżąca wysokość barometryczna w stopach.</param>
 /// <param name="RadioHeight">Bieżąca wysokość radiowa (RA) w stopach.</param>
 /// <param name="Bounds">Prostokąt taśmy wysokości w pikselach.</param>
 /// <param name="Span">Połowa zakresu wysokości widocznego na taśmie w stopach.</param>
 /// <returns>Współrzędna Y znacznika w pikselach albo <c>-1</c>, jeśli znacznik znajduje się poza taśmą lub dane są nieprawidłowe.</returns>
 Function MinimumTapeY(Const m : TPFDMinimum; Altitude, RadioHeight : Double; Bounds : TRect; Span : Double) : Integer;
 /// <summary>
 /// Rysuje znacznik minimum na krawędzi taśmy wysokości PFD (cyjanowy powyżej minimum, bursztynowy na lub poniżej minimum).
 /// </summary>
 /// <param name="c">Docelowe płótno <c>TCanvas</c>.</param>
 /// <param name="m">Aktywne minimum podejścia.</param>
 /// <param name="Altitude">Bieżąca wysokość barometryczna w stopach.</param>
 /// <param name="RadioHeight">Bieżąca wysokość radiowa w stopach.</param>
 /// <param name="Bounds">Prostokąt taśmy wysokości.</param>
 /// <param name="Span">Połowa zakresu wysokości widocznego na taśmie w stopach.</param>
 Procedure DrawMinimum(c : TCanvas; Const m : TPFDMinimum; Altitude, RadioHeight : Double; Bounds : TRect; Span : Double);
 /// <summary>
 /// Formatuje tekstową etykietę minimum podejścia (np. <c>BARO 250 ft</c>, <c>RADIO 200 ft</c>, <c>NO DH</c>).
 /// </summary>
 /// <param name="m">Aktywne minimum podejścia.</param>
 /// <returns>Etykieta tekstowa lub pusty napis dla <c>mkNone</c>.</returns>
 Function MinimumCaption(Const m : TPFDMinimum) : String;

Implementation

 Uses
  System.SysUtils, System.Math, InstrumentDataU, AirbusFMAU, ParameterNamesU;

 Function ReadFBWMinimum(Data : TAirbusData) : TPFDMinimum;
  Var
   Prefix : String;
   m      : Double;
   d      : Double;
   w      : Double;
  Begin
   Result.Kind := mkNone;
   Result.Feet := NaN;
   Prefix      := 'A32NX_FM1_';
   // Do not replace an explicitly invalid captain source with another FM's stale data.
   If Not InstrumentValid(Data.FBW(Prefix + 'MINIMUM_DESCENT_ALTITUDE')) And Not InstrumentValid(Data.FBW(Prefix + 'DECISION_HEIGHT')) And Not InstrumentValid(Data.FBW(Prefix + 'EIS_DISCRETE_WORD_2')) Then
    Prefix := 'A32NX_FM2_';
   w       := Data.ARINC(Prefix + 'EIS_DISCRETE_WORD_2');
   If AirbusBit(w, 29) Then
    Begin
     Result.Kind := mkNoDH;
     Exit;
    End;
   d := Data.ARINC(Prefix + 'DECISION_HEIGHT');
   m := Data.ARINC(Prefix + 'MINIMUM_DESCENT_ALTITUDE');
   If InstrumentValid(d) And (d >= 0) And (d <= 5000) Then
    Begin
     Result.Kind := mkRadio;
     Result.Feet := d;
    End
   Else If InstrumentValid(m) And (m >= -1500) And (m <= 60000) Then
    Begin
     Result.Kind := mkBaro;
     Result.Feet := m;
    End;
  End;

 Function MinimumTapeY(Const m : TPFDMinimum; Altitude, RadioHeight : Double; Bounds : TRect; Span : Double) : Integer;
  Var
   Delta : Double;
  Begin
   Result := -1;
   If Not InstrumentValid(m.Feet) Or (Span <= 0) Or (Bounds.Height < 1) Or Not InstrumentValid(Altitude) Then
    Exit;
   Case m.Kind Of
    mkBaro :
     Delta := Altitude - m.Feet;
    mkRadio :
     Begin
      If Not InstrumentValid(RadioHeight) Or (RadioHeight < 0) Then
       Exit;
      Delta := RadioHeight - m.Feet;
     End;
   Else
     Exit;
   End;
   // RADIO is a relative RA marker, never a fabricated absolute MSL minimum.
   If Abs(Delta) > Span Then
    Exit;
   Result := (Bounds.Top + Bounds.Bottom) Div 2 + Round(Delta / Span * (Bounds.Height Div 2));
  End;

 Function MinimumCaption(Const m : TPFDMinimum) : String;
  Begin
   Result := '';
   If m.Kind = mkNoDH Then
    Exit('NO DH');
   If Not InstrumentValid(m.Feet) Then
    Exit;
   If m.Kind = mkBaro Then
    Result := 'BARO '
   Else If m.Kind = mkRadio Then
    Result := 'RADIO '
   Else
    Exit;
   Result := Result + Format('%.0f', [ParameterDisplayValue('indicated_altitude', m.Feet)]) + ' ' + ParameterDisplayUnit('indicated_altitude');
  End;

 Procedure DrawMinimum(c : TCanvas; Const m : TPFDMinimum; Altitude, RadioHeight : Double; Bounds : TRect; Span : Double);
  Var
   y : Integer;
  Begin
   y := MinimumTapeY(m, Altitude, RadioHeight, Bounds, Span);
   If y < 0 Then
    Exit;
   c.Pen.Color := clAqua;
   c.Pen.Width := 3;
   If ((m.Kind = mkBaro) And (Altitude <= m.Feet)) Or ((m.Kind = mkRadio) And (RadioHeight <= m.Feet)) Then
    c.Pen.Color := $0000BFFF;
   c.MoveTo(Bounds.Left - 7, y - 5);
   c.LineTo(Bounds.Left, y);
   c.LineTo(Bounds.Left - 7, y + 5);
   c.MoveTo(Bounds.Left, y);
   c.LineTo(Bounds.Left + 3, y);
  End;

End.
