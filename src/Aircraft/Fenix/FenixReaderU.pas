{$StackFrames On}
/// <summary>
/// Czytnik zmiennych L:Var w trybie tylko do odczytu dla rodziny samolotów Fenix A320.
/// </summary>
/// <seealso cref="FenixCatalogU"/>
/// <seealso cref="AircraftLVarReaderU.TAircraftLVarReader"/>
Unit FenixReaderU;

Interface

 Uses
  System.SysUtils, AircraftLVarReaderU;

 Type
  /// <summary>
  /// Specjalizowany czytnik L:Var subskrybujący aktywny katalog zmiennych Fenix A320.
  /// </summary>
  /// <remarks>
  /// Dziedziczy obsługę SimConnect po <see cref="AircraftLVarReaderU.TAircraftLVarReader"/>
  /// i inicjalizuje listę zmiennych na podstawie tablicy <c>FenixFields</c> z <see cref="FenixCatalogU"/>.
  /// </remarks>
  TFenixReader = Class(TAircraftLVarReader)
   Public
    /// <summary>
    /// Tworzy instancję czytnika zmiennych L:Var dla samolotów Fenix.
    /// </summary>
    /// <param name="DLL">
    /// Opcjonalna ścieżka do biblioteki <c>SimConnect.dll</c>. Pusty ciąg powoduje użycie domyślnej ścieżki wyszukiwania.
    /// </param>
    Constructor Create(Const DLL : String = '');
  End;

Implementation

 Uses
  FenixCatalogU;

 Constructor TFenixReader.Create(Const DLL : String);
  Var
   Names : TArray<String>;
   i     : Integer;
  Begin
   SetLength(Names, FenixFieldCount);
   For i     := 0 To FenixFieldCount - 1 Do
    Names[i] := FenixFields[i].Name;
   Inherited Create(Names, 'MSFS FDR Fenix L-vars (read only)', DLL);
  End;

End.
