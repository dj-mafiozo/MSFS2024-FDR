{$StackFrames On}
/// <summary>
/// Czytnik obszarów SimConnect Client Data w trybie tylko do odczytu dla SDK PMDG 777.
/// </summary>
/// <remarks>
/// Subskrybuje 4 obszary danych: główną strukturę <c>PMDG_777X_Data</c> (indeks 0) oraz trzy ekrany CDU
/// (<c>PMDG_777X_CDU_0..2</c>, indeksy 1..3). Automatycznie ponawia połączenie po rozłączeniu symulatora
/// lub braku danych przez 30 sekund.
/// </remarks>
/// <seealso cref="PMDG777CatalogU"/>
/// <seealso cref="PMDG777DecodeU"/>
Unit PMDG777ReaderU;

Interface

 Uses
  Winapi.Windows, System.SysUtils, System.Generics.Collections, PMDG777CatalogU, LocalizationU;

 Type
  /// <summary>
  /// Klasa zarządzająca połączeniem SimConnect z obszarami Client Data samolotu PMDG 777.
  /// </summary>
  /// <threadsafety static="true" instance="false"/>
  TPMDG777Reader = Class
   Private
    fLib        : HMODULE;
    fHandle     : THandle;
    fDLL        : String;
    fError      : String;
    fNextRetry  : UInt64;
    fCheckAt    : UInt64;
    fBuffers    : Array [0..3] Of TBytes;
    fSeen       : Array [0..3] Of Boolean;
    fFailed     : Array [0..3] Of Boolean;
    fUpdated    : Array [0..3] Of UInt64;
    fPacketArea : TDictionary<DWORD, Integer>;
    fOpen       : Function(Var h : THandle; n : PAnsiChar; w : HWND; e : DWORD; EH : THandle; c : DWORD) : HRESULT; Stdcall;
    fClose      : Function(h : THandle) : HRESULT; Stdcall;
    fMap        : Function(h : THandle; Name : PAnsiChar; ID : DWORD) : HRESULT; Stdcall;
    fAdd        : Function(h : THandle; ID, Offset, Size : DWORD; Epsilon : Single; DatumID : DWORD) : HRESULT; Stdcall;
    fRequest    : Function(h : THandle; ID, RequestID, Definition, Period, Flags, Origin, Interval, Limit : DWORD) : HRESULT; Stdcall;
    fNext       : Function(h : THandle; Var p : Pointer; Var Size : DWORD) : HRESULT; Stdcall;
    fLast       : Function(h : THandle; Var ID : DWORD) : HRESULT; Stdcall;
    Procedure Track  (Area : Integer);
    Procedure Connect;
    Procedure Receive(p : Pointer; Size : DWORD; NowTick : UInt64);
   Public
    /// <summary>
    /// Tworzy instancję czytnika PMDG 777 bez natychmiastowego łączenia z symulatorem.
    /// </summary>
    /// <param name="DLL">
    /// Opcjonalna ścieżka do biblioteki <c>SimConnect.dll</c>. Pusty ciąg oznacza użycie pliku obok pliku wykonywalnego.
    /// </param>
    Constructor Create(Const DLL : String = '');
    /// <summary>
    /// Zamyka aktywne połączenie SimConnect i zwalnia zasoby wewnętrzne czytnika.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Zamyka sesję SimConnect, zwalnia bibliotekę DLL i zeruje zbuforowane migawki wszystkich 4 obszarów.
    /// </summary>
    Procedure   Close;
    /// <summary>
    /// Nawiązuje połączenie (jeśli rozłączone), odbiera oczekujące komunikaty SimConnect (do 512 na wywołanie)
    /// i nadzoruje limit czasu oczekiwania na pierwsze dane.
    /// </summary>
    Procedure   Tick;
    /// <summary>
    /// Zwraca kopię ostatnio odebranego bufora dla wskazanego obszaru Client Data oraz jego wiek w milisekundach.
    /// </summary>
    /// <param name="Area">Indeks obszaru: <c>0</c> = dane główne, <c>1..3</c> = CDU 0..2.</param>
    /// <param name="Data">Wyjściowa kopia bufora bajtów (pusta, gdy brak ważnych danych).</param>
    /// <param name="AgeMS">Wiek migawki w milisekundach względem bieżącego licznika <c>GetTickCount64</c>.</param>
    /// <returns>
    /// <c>True</c>, jeżeli obszar ma ważny, nieuszkodzony bufor; w przeciwnym razie <c>False</c>.
    /// </returns>
    Function    Snapshot(Area : Integer; Out Data : TBytes; Out AgeMS : UInt64) : Boolean;
    /// <summary>
    /// Ostatni komunikat błędu połączenia, mapowania lub wyjątku SimConnect (pusty przy braku błędu).
    /// </summary>
    /// <value>Tekstowy opis ostatniego błędu.</value>
    Property LastError : String Read fError;
    {$IFDEF PORT_TEST}
    /// <summary>
    /// Wstrzykuje surowy pakiet SimConnect bezpośrednio do odbiornika (dostępne wyłącznie przy zdefiniowanym <c>PORT_TEST</c>).
    /// </summary>
    /// <param name="p">Wskaźnik na strukturę <c>SIMCONNECT_RECV</c>.</param>
    /// <param name="Size">Rozmiar pakietu w bajtach.</param>
    /// <param name="NowTick">Znacznik czasu w milisekundach używany w testach deterministycznych.</param>
    Procedure Feed(p : Pointer; Size : DWORD; NowTick : UInt64); {$ENDIF}
  End;

 Const
  /// <summary>Identyfikatory obszarów Client Data SimConnect dla danych głównych oraz CDU 0..2.</summary>
  PMDG777AreaIDs : Array [0..3] Of DWORD = (PMDG777DataID, PMDG777CDU0ID, PMDG777CDU1ID, PMDG777CDU2ID);
/// <summary>Identyfikatory definicji Client Data SimConnect odpowiadające poszczególnym obszarom.</summary>
  PMDG777AreaDefinitions : Array [0..3] Of DWORD = (PMDG777DataDefinition, PMDG777CDU0Definition, PMDG777CDU1Definition, PMDG777CDU2Definition);
/// <summary>Oczekiwane rozmiary w bajtach dla każdego z 4 obszarów Client Data PMDG 777.</summary>
  PMDG777AreaSizes : Array [0..3] Of Integer = (PMDG777DataSize, PMDG777CDUSize, PMDG777CDUSize, PMDG777CDUSize);
/// <summary>Nazwy obszarów Client Data rejestrowane w SimConnect przez PMDG 777.</summary>
  PMDG777AreaNames : Array [0..3] Of String = (PMDG777DataName, 'PMDG_777X_CDU_0', 'PMDG_777X_CDU_1', 'PMDG_777X_CDU_2');

Implementation

 Constructor TPMDG777Reader.Create(Const DLL : String);
  Begin
   Inherited Create;
   fDLL := DLL;
   If fDLL = '' Then
    fDLL       := ExtractFilePath(ParamStr(0)) + 'SimConnect.dll';
   fPacketArea := TDictionary<DWORD, Integer>.Create;
  End;

 Destructor TPMDG777Reader.Destroy;
  Begin
   Close;
   fPacketArea.Free;
   Inherited;
  End;

 Procedure TPMDG777Reader.Close;
  Var
   i : Integer;
  Begin
   If (fHandle <> 0) And Assigned(fClose) Then
    fClose(fHandle);
   fHandle := 0;
   If fLib <> 0 Then
    FreeLibrary(fLib);
   fLib  := 0;
   For i := 0 To 3 Do
    Begin
     fBuffers[i] := Nil;
     fSeen[i]    := False;
     fFailed[i]  := False;
     fUpdated[i] := 0;
    End;
   fPacketArea.Clear;
   fNextRetry := 0;
   fCheckAt   := 0;
  End;

 Procedure TPMDG777Reader.Track(Area : Integer);
  Var
   ID : DWORD;
  Begin
   If Assigned(fLast) And (fLast(fHandle, ID) >= 0) Then
    fPacketArea.AddOrSetValue(ID, Area);
  End;

 Procedure TPMDG777Reader.Connect;
  Var
   i  : Integer;
   n  : AnsiString;
   HR : HRESULT;
  Begin
   fLib := LoadLibraryEx(PChar(fDLL), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
   If fLib = 0 Then
    RaiseLastOSError;
   @fOpen := GetProcAddress(fLib, 'SimConnect_Open');
   @fClose := GetProcAddress(fLib, 'SimConnect_Close');
   @fMap := GetProcAddress(fLib, 'SimConnect_MapClientDataNameToID');
   @fAdd := GetProcAddress(fLib, 'SimConnect_AddToClientDataDefinition');
   @fRequest := GetProcAddress(fLib, 'SimConnect_RequestClientData');
   @fNext := GetProcAddress(fLib, 'SimConnect_GetNextDispatch');
   @fLast := GetProcAddress(fLib, 'SimConnect_GetLastSentPacketID');
   If Not(Assigned(fOpen) And Assigned(fClose) And Assigned(fMap) And Assigned(fAdd) And Assigned(fRequest) And Assigned(fNext)) Then
    Raise Exception.Create(Tr('Incomplete SimConnect DLL for PMDG 777 Client Data'));
   If fOpen(fHandle, 'MSFS FDR PMDG 777 SDK (read only)', 0, 0, 0, 0) < 0 Then
    Raise Exception.Create(Tr('PMDG 777 SDK connection failed'));
   fCheckAt := GetTickCount64 + 30000;
   For i    := 0 To 3 Do
    Begin
     n  := AnsiString(PMDG777AreaNames[i]);
     HR := fMap(fHandle, PAnsiChar(n), PMDG777AreaIDs[i]);
     Track(i);
     If HR < 0 Then
      Begin
       fFailed[i] := True;
       fError     := 'PMDG SDK area mapping failed: ' + PMDG777AreaNames[i];
       Continue;
      End;
     HR := fAdd(fHandle, PMDG777AreaDefinitions[i], 0, PMDG777AreaSizes[i], 0, $FFFFFFFF);
     Track(i);
     If HR < 0 Then
      Begin
       fFailed[i] := True;
       fError     := 'PMDG SDK definition failed: ' + PMDG777AreaNames[i];
       Continue;
      End;
     // ON_SET receives SDK updates even when values happen to be unchanged.
     HR := fRequest(fHandle, PMDG777AreaIDs[i], 7000 + i, PMDG777AreaDefinitions[i], 3, 0, 0, 0, 0);
     Track(i);
     If HR < 0 Then
      Begin
       fFailed[i] := True;
       fError     := 'PMDG SDK subscription failed: ' + PMDG777AreaNames[i];
       Continue;
      End;
     // Seed from the current block; later ON_SET updates replace it atomically.
     HR := fRequest(fHandle, PMDG777AreaIDs[i], 7100 + i, PMDG777AreaDefinitions[i], 1, 0, 0, 0, 0);
     Track(i);
     If HR < 0 Then
      fError := 'PMDG SDK initial request failed: ' + PMDG777AreaNames[i];
    End;
  End;

 Procedure TPMDG777Reader.Receive(p : Pointer; Size : DWORD; NowTick : UInt64);
  Var
   ID     : DWORD;
   Req    : DWORD;
   Def    : DWORD;
   Flags  : DWORD;
   Count  : DWORD;
   Code   : DWORD;
   SendID : DWORD;
   Area   : Integer;
  Begin
   If (p = Nil) Or (Size < 12) Then
    Exit;
   Move(PByte(NativeUInt(p) + 8)^, ID, 4);
   Case ID Of
    1 :
     Begin
      If Size < 24 Then
       Exit;
      Move(PByte(NativeUInt(p) + 12)^, Code, 4);
      Move(PByte(NativeUInt(p) + 16)^, SendID, 4);
      If fPacketArea.TryGetValue(SendID, Area) Then
       Begin
        fFailed[Area] := True;
        fSeen[Area]   := False;
        fError        := Format('PMDG SDK %s: SimConnect exception %d', [PMDG777AreaNames[Area], Code]);
       End;
     End;
    3 :
     Begin
      fError := 'Simulator disconnected';
      Close;
      fNextRetry := NowTick + 2000;
     End;
    16 :
     Begin
      If Size < 40 Then
       Exit;
      Move(PByte(NativeUInt(p) + 12)^, Req, 4);
      Move(PByte(NativeUInt(p) + 20)^, Def, 4);
      Move(PByte(NativeUInt(p) + 24)^, Flags, 4);
      Move(PByte(NativeUInt(p) + 36)^, Count, 4);
      For Area := 0 To 3 Do
       If ((Req = DWORD(7000 + Area)) Or (Req = DWORD(7100 + Area))) And (Def = PMDG777AreaDefinitions[Area]) Then
        Begin
         If (Flags <> 0) Or (Count <> 1) Or (Size < DWORD(40 + PMDG777AreaSizes[Area])) Or fFailed[Area] Then
          Exit;
         SetLength(fBuffers[Area], PMDG777AreaSizes[Area]);
         Move(PByte(NativeUInt(p) + 40)^, fBuffers[Area][0], PMDG777AreaSizes[Area]);
         fUpdated[Area] := NowTick;
         fSeen[Area]    := True;
         Exit;
        End;
     End;
   End;
  End;

 Procedure TPMDG777Reader.Tick;
  Var
   p       : Pointer;
   Size    : DWORD;
   i       : Integer;
   NowTick : UInt64;
  Begin
   If (fHandle = 0) And (GetTickCount64 < fNextRetry) Then
    Exit;
   Try
    If fHandle = 0 Then
     Begin
      fError := '';
      Connect;
     End;
    For i := 1 To 512 Do
     Begin
      If fHandle = 0 Then
       Break;
      p    := Nil;
      Size := 0;
      If fNext(fHandle, p, Size) < 0 Then
       Break;
      Receive(p, Size, GetTickCount64);
     End;
    NowTick := GetTickCount64;
    If (fHandle <> 0) And (NowTick >= fCheckAt) Then
     Begin
      fCheckAt := NowTick + 30000;
      If Not fSeen[0] Or fFailed[0] Then
       Begin
        fError := 'No PMDG 777 data; check [SDK] EnableDataBroadcast=1';
        Close;
        fNextRetry := NowTick + 2000;
       End;
     End;
   Except
    On e : Exception Do
     Begin
      fError := e.Message;
      Close;
      fNextRetry := GetTickCount64 + 2000;
     End;
   End;
  End;

 Function TPMDG777Reader.Snapshot(Area : Integer; Out Data : TBytes; Out AgeMS : UInt64) : Boolean;
  Var
   t : UInt64;
  Begin
   Data   := Nil;
   AgeMS  := 0;
   Result := (Area >= 0) And (Area <= 3);
   If Not Result Then
    Exit;
   Result := fSeen[Area] And Not fFailed[Area];
   If Not Result Then
    Exit;
   Data := Copy(fBuffers[Area]);
   t    := GetTickCount64;
   If t >= fUpdated[Area] Then
    AgeMS := t - fUpdated[Area];
  End;
{$IFDEF PORT_TEST}

 Procedure TPMDG777Reader.Feed(p : Pointer; Size : DWORD; NowTick : UInt64);
  Begin
   Receive(p, Size, NowTick);
  End;
{$ENDIF}

End.
