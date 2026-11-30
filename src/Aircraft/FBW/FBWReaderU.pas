{$StackFrames On}
/// <summary>
/// Czytnik zmiennych L:Var w trybie tylko do odczytu dla samolotu FlyByWire A32NX.
/// </summary>
/// <seealso cref="FBWCatalogU"/>
/// <seealso cref="AircraftLVarReaderU.TAircraftLVarReader"/>
Unit FBWReaderU;

Interface

 Uses
  System.SysUtils, AircraftLVarReaderU;

 Type
  /// <summary>
  /// Specjalizowany czytnik L:Var subskrybujący pełny katalog zmiennych FlyByWire A32NX.
  /// </summary>
  /// <remarks>
  /// Dziedziczy mechanizm komunikacji SimConnect po <see cref="AircraftLVarReaderU.TAircraftLVarReader"/>
  /// i przekazuje do niego listę nazw z tablicy <c>FBWFields</c> w <see cref="FBWCatalogU"/>.
  /// </remarks>
  TFBWReader = Class(TAircraftLVarReader)
   Public
    /// <summary>
    /// Tworzy instancję czytnika zmiennych L:Var dla FlyByWire A32NX.
    /// </summary>
    /// <param name="DLL">
    /// Opcjonalna ścieżka do biblioteki <c>SimConnect.dll</c>. Pusty ciąg powoduje użycie domyślnej ścieżki wyszukiwania.
    /// </param>
    Constructor Create(Const DLL : String = '');
  End;

Implementation

 Uses
  FBWCatalogU;

 Constructor TFBWReader.Create(Const DLL : String);
  Var
   Names : TArray<String>;
   i     : Integer;
  Begin
   SetLength(Names, FBWFieldCount);
   For i     := 0 To FBWFieldCount - 1 Do
    Names[i] := FBWFields[i].Name;
   Inherited Create(Names, 'MSFS FDR FBW A32NX L-vars (read only)', DLL);
  End;

End.
