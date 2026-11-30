{$StackFrames On}
/// <summary>
/// Odczytuje wspólne zmienne L-var z grupy <c>AIRLINER_*</c> przez SimConnect
/// i udostępnia je jako migawkę JSON z opcjonalną sekcją referencyjnych prędkości V.
/// </summary>
Unit AirlinerVarsU;

Interface

 Uses
  System.JSON, AircraftLVarReaderU, AirlinerCatalogU;

 Type
  /// <summary>
  /// Czytnik wspólnych zmiennych L-var <c>AIRLINER_*</c> z katalogu <see cref="AirlinerCatalogU"/>.
  /// </summary>
  /// <remarks>
  /// Zmienne te są opcjonalne i zależne od samolotu; wartość zero nie dowodzi ich istnienia
  /// ani aktualności. Preferowane są dane z dedykowanych SDK/FMS konkretnego dodatku.
  /// </remarks>
  /// <threadsafety static="true" instance="false"/>
  TAirlinerVars = Class
   Private
    fReader : TAircraftLVarReader;
   Public
    /// <summary>
    /// Tworzy czytnik wszystkich zmiennych zdefiniowanych w <see cref="AirlinerCatalogU.AirlinerNames"/>.
    /// </summary>
    /// <param name="DLL">Opcjonalna ścieżka do biblioteki <c>SimConnect.dll</c>.</param>
    Constructor Create(Const DLL : String = '');
    /// <summary>Zwalnia wewnętrzny czytnik L-var.</summary>
    Destructor  Destroy; Override;
    /// <summary>Zamyka połączenie SimConnect czytnika L-var.</summary>
    Procedure   Close;
    /// <summary>Wykonuje cykliczny odbiór danych z kanału SimConnect.</summary>
    Procedure   Tick;
    /// <summary>
    /// Tworzy migawkę JSON bieżących wartości L-var wraz ze statusem i sekcją <c>performance_reference</c>.
    /// </summary>
    /// <remarks>
    /// Wywołujący przejmuje własność zwróconego obiektu <see cref="TJSONObject"/>.
    /// </remarks>
    /// <returns>Nowy obiekt <see cref="TJSONObject"/> z polami <c>source</c>, <c>status</c>, <c>fields</c>, <c>performance_reference</c> i <c>semantics</c>.</returns>
    Function    Snapshot : TJSONObject;
  End;

Implementation

 Uses
  System.SysUtils, System.Math;

 Constructor TAirlinerVars.Create(Const DLL : String);
  Var
   Names : TArray<String>;
   i     : Integer;
  Begin
   Inherited Create;
   SetLength(Names, AirlinerVarCount);
   For i     := 0 To High(AirlinerNames) Do
    Names[i] := AirlinerNames[i];
   fReader   := TAircraftLVarReader.Create(Names, 'MSFS FDR common AIRLINER L-vars', DLL, 1);
  End;

 Destructor TAirlinerVars.Destroy;
  Begin
   fReader.Free;
   Inherited;
  End;

 Procedure TAirlinerVars.Close;
  Begin
   fReader.Close;
  End;

 Procedure TAirlinerVars.Tick;
  Begin
   fReader.Tick;
  End;

 Function TAirlinerVars.Snapshot : TJSONObject;
  Const
   Keys : Array [0..2] Of String = ('v1_kt', 'vr_kt', 'v2_kt');
  Var
   v          : TArray<Double>;
   Age        : UInt64;
   i          : Integer;
   n          : Integer;
   Fields     : TJSONObject;
   References : TJSONObject;
  Begin
   n      := fReader.Snapshot(v, Age, 3000);
   Result := TJSONObject.Create;
   Result.AddPair('source', 'SimConnect L:*AIRLINER*');
   If n = AirlinerVarCount Then
    Result.AddPair('status', 'received_not_verified')
   Else If n > 0 Then
    Result.AddPair('status', 'partial')
   Else
    Result.AddPair('status', 'unavailable');
   Fields := TJSONObject.Create;
   Result.AddPair('fields', Fields);
   References := TJSONObject.Create;
   Result.AddPair('performance_reference', References);
   For i := 0 To High(AirlinerNames) Do
    Begin
     If IsNan(v[i]) Or IsInfinite(v[i]) Then
      Fields.AddPair(AirlinerNames[i], TJSONNull.Create)
     Else
      Fields.AddPair(AirlinerNames[i], TJSONNumber.Create(v[i]));
     If i < 3 Then
      Begin
       If Not IsNan(v[i]) And Not IsInfinite(v[i]) And (v[i] > 0) And (v[i] < 400) Then
        References.AddPair(Keys[i], TJSONNumber.Create(v[i]));
      End;
    End;
   Result.AddPair('semantics', 'Optional shared instrument L-vars. A transported zero does not prove the variable exists or that the aircraft publishes current data. Prefer aircraft-specific SDK/FMS references.');
  End;

End.
