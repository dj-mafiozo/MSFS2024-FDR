{$StackFrames On}
/// <summary>
/// Implementuje międzyprocesowy kanał pamięci współdzielonej (IPC) do publikowania
/// i odczytu ekranów MCDU z aplikacji FlightPadFMC (Win32) do rejestratora FDR (Win64).
/// </summary>
/// <remarks>
/// Struktury pakietów mają stały, spakowany układ binarny identyczny pomiędzy architekturami
/// 32- i 64-bitowymi. Dostęp do pamięci współdzielonej synchronizowany jest nazwanym muteksem
/// w przestrzeni <c>Local\</c>.
/// </remarks>
Unit FlightPadScreenIPCU;

Interface

 Uses
  Winapi.Windows, System.SysUtils;

 Const
  /// <summary>
  /// Stała długość tekstu ekranu w znakach UTF-16: 14 wierszy po 24 znaki oraz separator CRLF.
  /// </summary>
  FlightPadTextLength = 14 * 26; // 24 UTF-16 cells + CRLF per row
/// <summary>
/// Maksymalny dopuszczalny wiek sygnału heartbeat (w milisekundach), po którym pakiet uznaje się za nieaktualny.
/// </summary>
  FlightPadHeartbeatMS = 5000;
/// <summary>
/// Maksymalna długość bufora metadanych wyglądu (JSON) w znakach UTF-16 w pakiecie v2.
/// </summary>
  FlightPadAppearanceLength = 32768;

 Type
  // Fixed layout, shared unchanged between Win32 FlightPad and Win64 FDR.
  /// <summary>
  /// Spakowany pakiet pamięci współdzielonej w wersji 1 przenoszący tekst ekranu MCDU.
  /// </summary>
  /// <remarks>
  /// Układ binarny musi pozostać niezmieniony dla zachowania zgodności pomiędzy Win32 FlightPad a Win64 FDR.
  /// </remarks>
  TFlightPadScreenPacket = Packed Record
   /// <summary>Sygnatura magiczna pakietu (<c>$46504D43</c>).</summary>
   Magic : Cardinal;
   /// <summary>Wersja formatu pakietu (<c>1</c> dla podstawowego, <c>2</c> dla rozszerzonego).</summary>
   Version : Cardinal;
   /// <summary>Rozmiar struktury pakietu w bajtach służący do weryfikacji zgodności.</summary>
   PacketSize : Cardinal;
   /// <summary>Identyfikator procesu (PID) publikującego ekran.</summary>
   ProcessID : Cardinal;
   /// <summary>Znacznik czasu <c>GetTickCount64</c> ostatniego odświeżenia heartbeat.</summary>
   HeartbeatTick : UInt64;
   /// <summary>Znacznik czasu <c>GetTickCount64</c> ostatniej zmiany treści ekranu.</summary>
   ScreenTick : UInt64;
   /// <summary>Czas systemowy UTC (<see cref="TFileTime"/>) ostatniej zmiany treści ekranu.</summary>
   ScreenUTC : TFileTime;
   /// <summary>Flaga dostępności ekranu (<c>1</c> = dostępny, <c>0</c> = niedostępny).</summary>
   Available : Cardinal;
   /// <summary>Długość tekstu zapisanego w polu <see cref="Text"/> (oczekiwane <see cref="FlightPadTextLength"/>).</summary>
   TextLength : Cardinal;
   /// <summary>Bufor znaków UTF-16 z 14 wierszami ekranu zakończonymi CRLF.</summary>
   Text : Array [0..FlightPadTextLength - 1] Of WideChar;
  End;

/// <summary>
/// Spakowany pakiet pamięci współdzielonej w wersji 2 rozszerzony o metadane wyglądu JSON.
/// </summary>

  TFlightPadAppearancePacket = Packed Record
   /// <summary>Nagłówek bazowy z tekstem ekranu i znacznikami czasu.</summary>
   Header : TFlightPadScreenPacket;
   /// <summary>Długość napisu JSON w polu <see cref="Appearance"/>.</summary>
   AppearanceLength : Cardinal;
   /// <summary>Bufor UTF-16 z dodatkowymi metadanymi stylu i sygnalizatorów w formacie JSON.</summary>
   Appearance : Array [0..FlightPadAppearanceLength - 1] Of WideChar;
  End;

/// <summary>
/// Zdekodowana migawka stanu ekranu odczytana z kanału IPC FlightPadFMC.
/// </summary>

  TFlightPadScreenSnapshot = Record
   /// <summary>Czy ekran jest aktualnie dostępny i zawiera poprawny tekst.</summary>
   Available : Boolean;
   /// <summary>Opcjonalny JSON z metadanymi stylu, sygnalizatorów i strony CDU.</summary>
   AppearanceJSON : String;
   /// <summary>Treść ekranu (14 wierszy po 24 znaki z CRLF).</summary>
   Text : String;
   /// <summary>PID procesu publikującego migawkę.</summary>
   ProcessID : Cardinal;
   /// <summary>Znacznik <c>GetTickCount64</c> ostatniej zmiany ekranu.</summary>
   ScreenTick : UInt64;
   /// <summary>Znacznik czasu UTC (<see cref="TFileTime"/>) ostatniej zmiany ekranu.</summary>
   ScreenUTC : TFileTime;
  End;

/// <summary>
/// Wydawca ekranu MCDU zapisujący bieżący stan i metadane do pamięci współdzielonej Windows.
/// </summary>
/// <remarks>
/// Obsługuje profile <c>FenixA320</c> oraz <c>FBWA320</c>. Tworzy mapowania v1 (sam tekst)
/// oraz v2 (tekst + metadane wyglądu) chronione wspólnym muteksem.
/// </remarks>
/// <threadsafety static="true" instance="false"/>

  TFlightPadScreenPublisher = Class
   Private
    fMetaMap        : THandle;
    fMetaView       : Pointer;
    fLastAppearance : String;
    fMap            : THandle;
    fMutex          : THandle;
    fView           : Pointer;
    fLastText       : String;
    fLastAvailable  : Boolean;
    fScreenTick     : UInt64;
    fScreenUTC      : TFileTime;
   Public
    /// <summary>
    /// Tworzy obiekty pamięci współdzielonej i muteks dla wskazanego profilu samolotu.
    /// </summary>
    /// <param name="Profile">Nazwa profilu: <c>FenixA320</c> lub <c>FBWA320</c>.</param>
    Constructor Create(Const Profile : String);
    /// <summary>
    /// Oznacza ekran jako niedostępny i zwalnia wszystkie uchwyty mapowania oraz muteks.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Publikuje sam tekst ekranu bez metadanych wyglądu.
    /// </summary>
    /// <param name="Text">Tekst ekranu o długości <see cref="FlightPadTextLength"/>.</param>
    /// <param name="Available">Czy ekran jest dostępny.</param>
    Procedure   Publish(Const Text : String; Available : Boolean);
    /// <summary>
    /// Publikuje tekst ekranu oraz metadane wyglądu JSON do mapowań v1 i v2.
    /// </summary>
    /// <remarks>
    /// Aktualizuje <c>ScreenTick</c> i <c>ScreenUTC</c> wyłącznie przy zmianie tekstu,
    /// dostępności lub metadanych; przy braku zmian odświeża sam <c>HeartbeatTick</c>.
    /// </remarks>
    /// <param name="Text">Tekst ekranu o długości <see cref="FlightPadTextLength"/>.</param>
    /// <param name="AppearanceJSON">JSON z metadanymi stylu (maks. <see cref="FlightPadAppearanceLength"/> znaków).</param>
    /// <param name="Available">Czy ekran jest dostępny.</param>
    Procedure   PublishFull(Const Text, AppearanceJSON : String; Available : Boolean);
  End;

/// <summary>
/// Odczytuje pełny stan ekranu (w tym metadane v2) od konkretnego procesu wydawcy.
/// </summary>
/// <param name="Profile">Nazwa profilu (<c>FenixA320</c> lub <c>FBWA320</c>).</param>
/// <param name="PID">Identyfikator procesu wydawcy.</param>
/// <param name="Snapshot">Wyjściowa struktura z odczytaną migawką ekranu.</param>
/// <returns><c>True</c>, jeśli odczytano świeży, poprawny pakiet od wskazanego procesu; inaczej <c>False</c>.</returns>

 Function ReadFlightPadScreenStatePID(Const Profile : String; PID : Cardinal; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;

 /// <summary>
 /// Wyszukuje aktywny proces wydawcy dla profilu i odczytuje pełny stan ekranu (z metadanymi v2).
 /// </summary>
 /// <param name="Profile">Nazwa profilu (<c>FenixA320</c> lub <c>FBWA320</c>).</param>
 /// <param name="Snapshot">Wyjściowa struktura z odczytaną migawką ekranu.</param>
 /// <returns><c>True</c>, jeśli znaleziono aktywnego wydawcę i odczytano poprawny stan; inaczej <c>False</c>.</returns>
 Function ReadFlightPadScreenState(Const Profile : String; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;

 /// <summary>
 /// Wyszukuje aktywny proces wydawcy i odczytuje dostępny tekst ekranu z pakietu v1.
 /// </summary>
 /// <param name="Profile">Nazwa profilu (<c>FenixA320</c> lub <c>FBWA320</c>).</param>
 /// <param name="Snapshot">Wyjściowa struktura z odczytanym tekstem ekranu.</param>
 /// <returns><c>True</c>, jeśli ekran jest dostępny i przeszedł walidację formatu; inaczej <c>False</c>.</returns>
 Function ReadFlightPadScreen(Const Profile : String; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;

 /// <summary>
 /// Odczytuje dostępny tekst ekranu z pakietu v1 dla wskazanego PID procesu.
 /// </summary>
 /// <param name="Profile">Nazwa profilu (<c>FenixA320</c> lub <c>FBWA320</c>).</param>
 /// <param name="PID">Identyfikator procesu wydawcy.</param>
 /// <param name="Snapshot">Wyjściowa struktura z odczytanym tekstem ekranu.</param>
 /// <returns><c>True</c>, jeśli pakiet v1 jest świeży, dostępny i ma poprawny układ 14x24+CRLF; inaczej <c>False</c>.</returns>
 Function ReadFlightPadScreenPID(Const Profile : String; PID : Cardinal; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;

Implementation

 Uses
  Winapi.TlHelp32;

 Const
  ScreenMagic = $46504D43;

 Function ObjectName(Const Profile : String; PID : Cardinal) : String;
  Begin
   Result := 'Local\FlightPadFMC.Screen.v1.' + Profile + '.' + IntToStr(PID);
  End;

 Constructor TFlightPadScreenPublisher.Create(Const Profile : String);
  Var
   Name : String;
  Begin
   Inherited Create;
   If (Profile <> 'FenixA320') And (Profile <> 'FBWA320') Then
    Exit;
   Name   := ObjectName(Profile, GetCurrentProcessId);
   fMutex := CreateMutex(Nil, False, PChar(Name + '.Lock'));
   If fMutex = 0 Then
    Exit;
   fMap := CreateFileMapping(INVALID_HANDLE_VALUE, Nil, PAGE_READWRITE, 0, SizeOf(TFlightPadScreenPacket), PChar(Name));
   If fMap = 0 Then
    Exit;
   fView    := MapViewOfFile(fMap, FILE_MAP_WRITE, 0, 0, SizeOf(TFlightPadScreenPacket));
   Name     := StringReplace(Name, '.v1.', '.v2.', []);
   fMetaMap := CreateFileMapping(INVALID_HANDLE_VALUE, Nil, PAGE_READWRITE, 0, SizeOf(TFlightPadAppearancePacket), PChar(Name));
   If fMetaMap <> 0 Then
    fMetaView := MapViewOfFile(fMetaMap, FILE_MAP_WRITE, 0, 0, SizeOf(TFlightPadAppearancePacket));
  End;

 Destructor TFlightPadScreenPublisher.Destroy;
  Begin
   Publish('', False);
   If fMetaView <> Nil Then
    UnmapViewOfFile(fMetaView);
   If fMetaMap <> 0 Then
    CloseHandle(fMetaMap);
   If fView <> Nil Then
    UnmapViewOfFile(fView);
   If fMap <> 0 Then
    CloseHandle(fMap);
   If fMutex <> 0 Then
    CloseHandle(fMutex);
   Inherited;
  End;

 Procedure TFlightPadScreenPublisher.Publish(Const Text : String; Available : Boolean);
  Begin
   PublishFull(Text, '', Available);
  End;

 Procedure TFlightPadScreenPublisher.PublishFull(Const Text, AppearanceJSON : String; Available : Boolean);
  Var
   Full : TFlightPadAppearancePacket;
   p    : TFlightPadScreenPacket;
   w    : DWORD;
  Begin
   If (fView = Nil) Or (fMutex = 0) Then
    Exit;
   Available := Available And (Length(Text) = FlightPadTextLength) And (Length(AppearanceJSON) <= FlightPadAppearanceLength);
   w         := WaitForSingleObject(fMutex, 0);
   If (w <> WAIT_OBJECT_0) And (w <> WAIT_ABANDONED) Then
    Exit;
   Try
    If (Text <> fLastText) Or (Available <> fLastAvailable) Or (AppearanceJSON <> fLastAppearance) Or (fScreenTick = 0) Then
     Begin
      fScreenTick := GetTickCount64;
      GetSystemTimeAsFileTime(fScreenUTC);
      fLastAppearance := AppearanceJSON;
      fLastText       := Text;
      fLastAvailable  := Available;
     End;
    FillChar(p, SizeOf(p), 0);
    p.Magic         := ScreenMagic;
    p.Version       := 1;
    p.PacketSize    := SizeOf(p);
    p.ProcessID     := GetCurrentProcessId;
    p.HeartbeatTick := GetTickCount64;
    p.ScreenTick    := fScreenTick;
    p.ScreenUTC     := fScreenUTC;
    If Available Then
     Begin
      p.Available  := 1;
      p.TextLength := Length(Text);
      Move(PChar(Text)^, p.Text[0], Length(Text) * SizeOf(WideChar));
     End;
    Move(p, fView^, SizeOf(p));
    If fMetaView <> Nil Then
     Begin
      FillChar(Full, SizeOf(Full), 0);
      Full.Header            := p;
      Full.Header.Version    := 2;
      Full.Header.PacketSize := SizeOf(Full);
      If Length(Text) = FlightPadTextLength Then
       Begin
        Full.Header.TextLength := Length(Text);
        Move(PChar(Text)^, Full.Header.Text[0], Length(Text) * SizeOf(WideChar));
       End;
      If (Length(AppearanceJSON) > 0) And (Length(AppearanceJSON) <= FlightPadAppearanceLength) Then
       Begin
        Full.AppearanceLength := Length(AppearanceJSON);
        Move(PChar(AppearanceJSON)^, Full.Appearance[0], Length(AppearanceJSON) * SizeOf(WideChar));
       End;
      Move(Full, fMetaView^, SizeOf(Full));
     End;
   Finally
    ReleaseMutex(fMutex);
   End;
  End;

 Function ReadFlightPadScreenPID(Const Profile : String; PID : Cardinal; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;
  Var
   m       : THandle;
   Lock    : THandle;
   View    : Pointer;
   p       : TFlightPadScreenPacket;
   Name    : String;
   w       : DWORD;
   NowTick : UInt64;
   r       : Integer;
  Begin
   Result              := False;
   Snapshot            := Default(TFlightPadScreenSnapshot);
   Snapshot.Text       := '';
   Snapshot.ProcessID  := 0;
   Snapshot.ScreenTick := 0;
   FillChar(Snapshot.ScreenUTC, SizeOf(Snapshot.ScreenUTC), 0);
   Name := ObjectName(Profile, PID);
   Lock := OpenMutex(SYNCHRONIZE Or MUTEX_MODIFY_STATE, False, PChar(Name + '.Lock'));
   If Lock = 0 Then
    Exit;
   Try
    m := OpenFileMapping(FILE_MAP_READ, False, PChar(Name));
    If m = 0 Then
     Exit;
    Try
     View := MapViewOfFile(m, FILE_MAP_READ, 0, 0, SizeOf(p));
     If View = Nil Then
      Exit;
     Try
      w := WaitForSingleObject(Lock, 0);
      If (w <> WAIT_OBJECT_0) And (w <> WAIT_ABANDONED) Then
       Exit;
      Try
       Move(View^, p, SizeOf(p));
      Finally
       ReleaseMutex(Lock);
      End;
     Finally
      UnmapViewOfFile(View);
     End;
    Finally
     CloseHandle(m);
    End;
   Finally
    CloseHandle(Lock);
   End;
   NowTick := GetTickCount64;
   If (p.Magic <> ScreenMagic) Or (p.Version <> 1) Or (p.PacketSize <> SizeOf(p)) Or (p.ProcessID <> PID) Or (p.Available <> 1) Or (p.TextLength <> FlightPadTextLength) Or (p.HeartbeatTick > NowTick) Or (NowTick - p.HeartbeatTick > FlightPadHeartbeatMS) Then
    Exit;
   For r := 0 To 13 Do
    If (p.Text[r * 26 + 24] <> #13) Or (p.Text[r * 26 + 25] <> #10) Then
     Exit;
   SetString(Snapshot.Text, PWideChar(@p.Text[0]), p.TextLength);
   If Pos(#0, Snapshot.Text) > 0 Then
    Begin
     Snapshot.Text := '';
     Exit;
    End;
   Snapshot.Available  := True;
   Snapshot.ProcessID  := PID;
   Snapshot.ScreenTick := p.ScreenTick;
   Snapshot.ScreenUTC  := p.ScreenUTC;
   Result              := True;
  End;

 Function ReadFlightPadScreen(Const Profile : String; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;
  Var
   Processes : THandle;
   Entry     : TProcessEntry32;
   Candidate : TFlightPadScreenSnapshot;
  Begin
   Result              := False;
   Snapshot            := Default(TFlightPadScreenSnapshot);
   Snapshot.Text       := '';
   Snapshot.ProcessID  := 0;
   Snapshot.ScreenTick := 0;
   FillChar(Snapshot.ScreenUTC, SizeOf(Snapshot.ScreenUTC), 0);
   Processes := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
   If Processes = INVALID_HANDLE_VALUE Then
    Exit;
   Try
    Entry.dwSize := SizeOf(Entry);
    If Process32First(Processes, Entry) Then
     Repeat
      If ReadFlightPadScreenPID(Profile, Entry.th32ProcessID, Candidate) Then
       If Not Result Or (Candidate.ScreenTick > Snapshot.ScreenTick) Then
        Begin
         Snapshot := Candidate;
         Result   := True;
        End;
     Until Not Process32Next(Processes, Entry);
   Finally
    CloseHandle(Processes);
   End;
  End;

 Function ReadAppearancePID(Const Profile : String; PID : Cardinal; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;
  Var
   m    : THandle;
   Lock : THandle;
   View : Pointer;
   p    : TFlightPadAppearancePacket;
   Name : String;
   w    : DWORD;
   t    : UInt64;
   r    : Integer;
  Begin
   Result   := False;
   Snapshot := Default(TFlightPadScreenSnapshot);
   Name     := ObjectName(Profile, PID);
   Lock     := OpenMutex(SYNCHRONIZE Or MUTEX_MODIFY_STATE, False, PChar(Name + '.Lock'));
   If Lock = 0 Then
    Exit;
   Try
    Name := StringReplace(Name, '.v1.', '.v2.', []);
    m    := OpenFileMapping(FILE_MAP_READ, False, PChar(Name));
    If m = 0 Then
     Exit;
    Try
     View := MapViewOfFile(m, FILE_MAP_READ, 0, 0, SizeOf(p));
     If View = Nil Then
      Exit;
     Try
      w := WaitForSingleObject(Lock, 0);
      If (w <> WAIT_OBJECT_0) And (w <> WAIT_ABANDONED) Then
       Exit;
      Try
       Move(View^, p, SizeOf(p));
      Finally
       ReleaseMutex(Lock);
      End;
     Finally
      UnmapViewOfFile(View);
     End;
    Finally
     CloseHandle(m);
    End;
   Finally
    CloseHandle(Lock);
   End;
   t := GetTickCount64;
   If (p.Header.Magic <> ScreenMagic) Or (p.Header.Version <> 2) Or (p.Header.PacketSize <> SizeOf(p)) Or (p.Header.ProcessID <> PID) Or (p.Header.Available > 1) Or (p.Header.HeartbeatTick > t) Or (t - p.Header.HeartbeatTick > FlightPadHeartbeatMS) Or (p.AppearanceLength > FlightPadAppearanceLength) Or (p.Header.TextLength > FlightPadTextLength) Then
    Exit;
   If (p.Header.Available = 1) And (p.Header.TextLength <> FlightPadTextLength) Then
    Exit;
   If p.Header.TextLength > 0 Then
    Begin
     If p.Header.TextLength <> FlightPadTextLength Then
      Exit;
     For r := 0 To 13 Do
      If (p.Header.Text[r * 26 + 24] <> #13) Or (p.Header.Text[r * 26 + 25] <> #10) Then
       Exit;
     SetString(Snapshot.Text, PWideChar(@p.Header.Text[0]), p.Header.TextLength);
     If Pos(#0, Snapshot.Text) > 0 Then
      Exit;
    End;
   SetString(Snapshot.AppearanceJSON, PWideChar(@p.Appearance[0]), p.AppearanceLength);
   If Pos(#0, Snapshot.AppearanceJSON) > 0 Then
    Exit;
   Snapshot.Available  := p.Header.Available = 1;
   Snapshot.ProcessID  := PID;
   Snapshot.ScreenTick := p.Header.ScreenTick;
   Snapshot.ScreenUTC  := p.Header.ScreenUTC;
   Result              := True;
  End;

 Function ReadFlightPadScreenStatePID(Const Profile : String; PID : Cardinal; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;
  Begin
   Result := ReadAppearancePID(Profile, PID, Snapshot);
   If Not Result Then
    Result := ReadFlightPadScreenPID(Profile, PID, Snapshot);
  End;

 Function ReadFlightPadScreenState(Const Profile : String; Out Snapshot : TFlightPadScreenSnapshot) : Boolean;
  Var
   Processes : THandle;
   Entry     : TProcessEntry32;
   Candidate : TFlightPadScreenSnapshot;
  Begin
   Result    := False;
   Snapshot  := Default(TFlightPadScreenSnapshot);
   Processes := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
   If Processes = INVALID_HANDLE_VALUE Then
    Exit;
   Try
    Entry.dwSize := SizeOf(Entry);
    If Process32First(Processes, Entry) Then
     Repeat
      If ReadAppearancePID(Profile, Entry.th32ProcessID, Candidate) Then
       If Not Result Or (Candidate.ScreenTick > Snapshot.ScreenTick) Then
        Begin
         Snapshot := Candidate;
         Result   := True;
        End;
     Until Not Process32Next(Processes, Entry);
   Finally
    CloseHandle(Processes);
   End;
   If Not Result Then
    Result := ReadFlightPadScreen(Profile, Snapshot);
  End;

End.
