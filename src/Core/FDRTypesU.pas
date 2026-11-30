{$StackFrames On}
/// <summary>
///  Podstawowe typy rejestratora danych lotu oraz funkcje pomocnicze znaczników czasu i kodowania odczytów.
/// </summary>
Unit FDRTypesU;

Interface

 Uses
  Winapi.Windows, System.SysUtils;

 Type
  /// <summary>
  ///  Pojedynczy znormalizowany odczyt parametru telemetrycznego wraz z jego surową reprezentacją binarną.
  /// </summary>
  TReading = Record
   /// <summary>Nazwa zmiennej lub parametru telemetrycznego.</summary>
   Name : String;
   /// <summary>Identyfikator źródła danych (np. modułu symulatora lub dodatku).</summary>
   Source : String;
   /// <summary>Typ danych surowej wartości (<c>float64</c>, <c>int32</c>, <c>char</c> lub bajt).</summary>
   Kind : String;
   /// <summary>Jednostka miary parametru.</summary>
   Units : String;
   /// <summary>Szesnastkowy zapis surowych bajtów odczytu.</summary>
   RawHex : String;
   /// <summary>Tekstowa reprezentacja zdekodowanej wartości w formacie niezależnym od ustawień regionalnych.</summary>
   ValueText : String;
  End;

/// <summary>
///  Dynamiczna tablica odczytów telemetrycznych <see cref="TReading"/>.
/// </summary>

  TReadings = Array Of TReading;

/// <summary>
///  Precyzyjny znacznik czasu przechwycenia próbki, łączący czas zegarowy UTC oraz licznik monotoniczny QPC.
/// </summary>

  TCaptureTime = Record
   /// <summary>Czas UTC wyrażony w mikrosekundach od epoki Unix (1970-01-01T00:00:00Z).</summary>
   UTCUS : Int64;
   /// <summary>Wartość monotonicznego licznika wysokiej rozdzielczości (<c>QueryPerformanceCounter</c>).</summary>
   QPC : Int64;
  End;

/// <summary>
///  Pobiera bieżący precyzyjny znacznik czasu UTC oraz wartość licznika <c>QueryPerformanceCounter</c>.
/// </summary>
/// <returns>
///  Rekord <see cref="TCaptureTime"/> z czasem UTC w mikrosekundach (epoka Unix) i wartością QPC.
/// </returns>

 Function CaptureTime : TCaptureTime;

 /// <summary>
 ///  Konwertuje bufor pamięci na wielkoliterowy łańcuch szesnastkowy.
 /// </summary>
 /// <param name="p">Wskaźnik na początek bufora bajtów do zakodowania.</param>
 /// <param name="Size">Liczba bajtów do odczytania z bufora <paramref name="p"/>.</param>
 /// <returns>Łańcuch o długości <c>Size * 2</c> zawierający zapis szesnastkowy bajtów.</returns>
 Function HexBytes(p : Pointer; Size : Integer) : String;

 /// <summary>
 ///  Tworzy rekord <see cref="TReading"/> na podstawie metadanych i surowego bufora pamięci.
 /// </summary>
 /// <remarks>
 ///  Koduje surowe bajty do pola <c>RawHex</c> przez <see cref="HexBytes"/>, a następnie dekoduje
 ///  <c>ValueText</c> zgodnie z <paramref name="Kind"/>: <c>float64</c> (8 bajtów, separator dziesiętny <c>.</c>),
 ///  <c>int32</c> (4 bajty), <c>char</c> (łańcuch ANSI o długości <paramref name="Size"/>) lub pojedynczy bajt
 ///  dla pozostałych typów.
 /// </remarks>
 /// <param name="Name">Nazwa parametru.</param>
 /// <param name="Source">Źródło odczytu.</param>
 /// <param name="Kind">Typ surowej wartości (<c>float64</c>, <c>int32</c>, <c>char</c> lub inny).</param>
 /// <param name="Units">Jednostka miary.</param>
 /// <param name="p">Wskaźnik na bufor zawierający surową wartość.</param>
 /// <param name="Size">Rozmiar bufora w bajtach.</param>
 /// <returns>Wypełniony rekord <see cref="TReading"/>.</returns>
 Function MakeReading(Const Name, Source, Kind, Units : String; p : Pointer; Size : Integer) : TReading;

Implementation

 Procedure PreciseFileTime(Out FT : TFileTime); Stdcall; External 'kernel32.dll' Name 'GetSystemTimePreciseAsFileTime';

 Function CaptureTime : TCaptureTime;
  Var
   FT    : TFileTime;
   Ticks : UInt64;
  Begin
   PreciseFileTime(FT);
   QueryPerformanceCounter(Result.QPC);
   Ticks        := (UInt64(FT.dwHighDateTime) Shl 32) Or FT.dwLowDateTime;
   Result.UTCUS := Int64(Ticks Div 10) - 11644473600000000;
  End;

 Function HexBytes(p : Pointer; Size : Integer) : String;
  Const
   Digits : String = '0123456789ABCDEF';
  Var
   i : Integer;
   b : Byte;
  Begin
   SetLength(Result, Size * 2);
   For i := 0 To Size - 1 Do
    Begin
     b                 := PByte(NativeUInt(p) + NativeUInt(i))^;
     Result[i * 2 + 1] := Digits[b Shr 4 + 1];
     Result[i * 2 + 2] := Digits[(b And 15) + 1];
    End;
  End;

 Function MakeReading(Const Name, Source, Kind, Units : String; p : Pointer; Size : Integer) : TReading;
  Var
   d  : Double;
   n  : Integer;
   a  : AnsiString;
   FS : TFormatSettings;
  Begin
   Result.Name   := Name;
   Result.Source := Source;
   Result.Kind   := Kind;
   Result.Units  := Units;
   Result.RawHex := HexBytes(p, Size);
   If Kind = 'float64' Then
    Begin
     Move(p^, d, 8);
     FS                  := TFormatSettings.Create;
     FS.DecimalSeparator := '.';
     Result.ValueText    := FloatToStrF(d, ffGeneral, 17, 0, FS);
    End
   Else If Kind = 'int32' Then
    Begin
     Move(p^, n, 4);
     Result.ValueText := IntToStr(n);
    End
   Else If Kind = 'char' Then
    Begin
     SetString(a, PAnsiChar(p), Size);
     Result.ValueText := String(a);
    End
   Else
    Result.ValueText := IntToStr(PByte(p)^);
  End;

End.
