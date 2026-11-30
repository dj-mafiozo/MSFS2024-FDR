{$StackFrames On}
/// <summary>
/// Zapewnia ujednolicone zaokrąglanie i porównywanie wartości liczbowych JSON
/// na potrzeby różnicowego kodowania kontekstu analizy lotu.
/// </summary>
/// <remarks>
/// Eliminuje szum zmiennoprzecinkowy przy porównywaniu kolejnych próbek telemetrycznych
/// oraz normalizuje reprezentację liczb (w tym <c>-0</c>, <c>NaN</c> i nieskończoność).
/// </remarks>
Unit AnalysisPrecisionU;

Interface

 Uses
  System.JSON;

 Const
  /// <summary>
  /// Strefa nieczułości (deadband) stosowana przy porównywaniu liczb zmiennoprzecinkowych
  /// w <see cref="AnalysisValuesEqual"/>.
  /// </summary>
  AnalysisDeadband = 0.0015;

/// <summary>
/// Rekurencyjnie tworzy kopię drzewa JSON z zaokrągleniem liczb zmiennoprzecinkowych do 3 miejsc po przecinku.
/// </summary>
/// <remarks>
/// Literały całkowite są zachowywane bez zmian. Wartości <c>NaN</c> i nieskończone są
/// konwertowane na <see cref="TJSONNull"/>, a <c>-0</c> normalizowane do <c>0</c>.
/// Wywołujący przejmuje własność zwróconego obiektu <see cref="TJSONValue"/>.
/// </remarks>
/// <param name="Value">Źródłowa wartość JSON (obiekt, tablica, liczba lub typ prosty).</param>
/// <returns>Nowa, niezależna kopia <see cref="TJSONValue"/> po normalizacji precyzji.</returns>

 Function RoundAnalysisJSON(Value : TJSONValue) : TJSONValue;

 /// <summary>
 /// Porównuje dwie wartości JSON z uwzględnieniem strefy nieczułości <see cref="AnalysisDeadband"/>.
 /// </summary>
 /// <remarks>
 /// Liczby całkowite porównywane są dokładnie; liczby zmiennoprzecinkowe są uznawane za równe,
 /// gdy obie są skończone i ich różnica bezwzględna nie przekracza <see cref="AnalysisDeadband"/>.
 /// Tablice i obiekty porównywane są rekurencyjnie, a pozostałe typy na podstawie serializacji JSON.
 /// </remarks>
 /// <param name="a">Pierwsza wartość JSON (może być <c>nil</c>).</param>
 /// <param name="b">Druga wartość JSON (może być <c>nil</c>).</param>
 /// <returns><c>True</c>, jeśli wartości są równoważne w granicach przyjętej precyzji; inaczej <c>False</c>.</returns>
 Function AnalysisValuesEqual(a, b : TJSONValue) : Boolean;

Implementation

 Uses
  System.SysUtils, System.Math, System.Generics.Collections;

 Function IntegerLiteral(Const s : String) : Boolean;
  Var
   n : Int64;
  Begin
   Result := TryStrToInt64(s, n);
  End;

 Function RoundAnalysisJSON(Value : TJSONValue) : TJSONValue;
  Var
   p  : TJSONPair;
   v  : TJSONValue;
   o  : TJSONObject;
   a  : TJSONArray;
   n  : Double;
   FS : TFormatSettings;
   s  : String;
  Begin
   If Value Is TJSONObject Then
    Begin
     o      := TJSONObject.Create;
     Result := o;
     Try
      For p In TJSONObject(Value) Do
       o.AddPair(p.JsonString.Value, RoundAnalysisJSON(p.JsonValue));
     Except
      o.Free;
      Raise;
     End;
    End
   Else If Value Is TJSONArray Then
    Begin
     a      := TJSONArray.Create;
     Result := a;
     Try
      For v In TJSONArray(Value) Do
       a.AddElement(RoundAnalysisJSON(v));
     Except
      a.Free;
      Raise;
     End;
    End
   Else If Value Is TJSONNumber Then
    Begin
     If IntegerLiteral(Value.Value) Then
      Exit(TJSONNumber.Create(Value.Value));
     n := TJSONNumber(Value).AsDouble;
     If IsNan(n) Or IsInfinite(n) Then
      Exit(TJSONNull.Create);
     FS                  := TFormatSettings.Create;
     FS.DecimalSeparator := '.';
     s                   := FormatFloat('0.###', n, FS);
     If s = '-0' Then
      s     := '0';
     Result := TJSONNumber.Create(s);
    End
   Else
    Result := TJSONObject.ParseJSONValue(Value.ToJSON);
  End;

 Function AnalysisValuesEqual(a, b : TJSONValue) : Boolean;
  Var
   i : Integer;
   p : TJSONPair;
   n : Double;
   m : Double;
  Begin
   If (a = Nil) Or (b = Nil) Then
    Exit(a = b);
   If (a Is TJSONNumber) And (b Is TJSONNumber) Then
    Begin
     If IntegerLiteral(a.Value) And IntegerLiteral(b.Value) Then
      Exit(a.Value = b.Value);
     n := TJSONNumber(a).AsDouble;
     m := TJSONNumber(b).AsDouble;
     Exit(Not IsNan(n) And Not IsNan(m) And Not IsInfinite(n) And Not IsInfinite(m) And (Abs(n - m) <= AnalysisDeadband + 1E-12));
    End;
   If (a Is TJSONArray) And (b Is TJSONArray) Then
    Begin
     If TJSONArray(a).Count <> TJSONArray(b).Count Then
      Exit(False);
     For i := 0 To TJSONArray(a).Count - 1 Do
      If Not AnalysisValuesEqual(TJSONArray(a).Items[i], TJSONArray(b).Items[i]) Then
       Exit(False);
     Exit(True);
    End;
   If (a Is TJSONObject) And (b Is TJSONObject) Then
    Begin
     If TJSONObject(a).Count <> TJSONObject(b).Count Then
      Exit(False);
     For p In TJSONObject(a) Do
      If Not AnalysisValuesEqual(p.JsonValue, TJSONObject(b).GetValue(p.JsonString.Value)) Then
       Exit(False);
     Exit(True);
    End;
   Result := a.ToJSON = b.ToJSON;
  End;

End.
