{$StackFrames On}
/// <summary>
///  Wątek roboczy uruchamiający rejestrator lotu w tle z bezpieczną komunikacją komend i odczytem stanu.
/// </summary>
/// <threadsafety static="true" instance="true"/>
Unit RecorderWorkerU;

Interface

 Uses
  System.Classes, System.SysUtils, System.SyncObjs, System.Generics.Collections,
  LocalizationU, FlightRecorderU;

 Type
  /// <summary>
  ///  Niemutowalna migawka bieżącego stanu wątku rejestratora udostępniana interfejsowi użytkownika.
  /// </summary>
  TRecorderState = Record
   /// <summary>Identyfikator aktualnie nagrywanego lotu (<c>0</c>, gdy brak aktywnego lotu).</summary>
   Trip : Integer;
   /// <summary>Systemowy identyfikator wątku roboczego (<c>GetCurrentThreadId</c>).</summary>
   WorkerThreadID : Cardinal;
   /// <summary>Zlokalizowany opis bieżącego statusu rejestratora.</summary>
   Status : String;
   /// <summary>Podsumowanie aktualnie załadowanego planu lotu.</summary>
   Plan : String;
   /// <summary>Komunikat ostatniego błędu lub pusty łańcuch, jeśli nie wystąpił błąd.</summary>
   Error : String;
   /// <summary>Wskazuje, czy wykryta wersja symulatora jest obsługiwana.</summary>
   SimulatorSupported : Boolean;
   /// <summary>Nazwa wykrytego nieobsługiwanego symulatora (jeśli <see cref="SimulatorSupported"/> ma wartość <c>False</c>).</summary>
   UnsupportedSimulator : String;
   /// <summary><c>True</c>, gdy wątek zakończył inicjalizację bazy i rejestratora.</summary>
   Ready : Boolean;
   /// <summary><c>True</c>, gdy wątek zakończył działanie z powodu nieobsłużonego błędu.</summary>
   Failed : Boolean;
  End;

/// <summary>
///  Polecenie kolejkowane z wątku UI do wykonania w wątku roboczym <see cref="TRecorderWorker"/>.
/// </summary>

  TRecorderCommand = Record
   /// <summary>Nazwa/rodzaj polecenia (np. ładowanie planu, żądanie METAR, zatrzymanie).</summary>
   Kind : String;
   /// <summary>Opcjonalny argument tekstowy polecenia (np. ścieżka pliku).</summary>
   Value : String;
   /// <summary>Opcjonalny argument liczbowy polecenia (np. identyfikator lotu).</summary>
   ID : Integer;
  End;

/// <summary>
///  Wątek tła utrzymujący połączenie SimConnect, bazę danych nagrań i pętlę <see cref="FlightRecorderU.TFlightRecorder"/>.
/// </summary>
/// <remarks>
///  Wątek jest tworzony w stanie wstrzymanym (<c>CreateSuspended = True</c>); wywołujący uruchamia go
///  metodą <c>Start</c>. Metody publiczne <see cref="Configure"/>, <see cref="Command"/> oraz
///  <see cref="Snapshot"/> są bezpieczne wątkowo.
/// </remarks>

  TRecorderWorker = Class(TThread)
   Private
    fLock       : TCriticalSection;
    fWake       : TEvent;
    fCommands   : TList<TRecorderCommand>;
    fState      : TRecorderState;
    fPath       : String;
    fRoot       : String;
    fPlan       : String;
    fBridgePort : Integer;
    fInterval   : Integer;
    fEnabled    : Boolean;
    fConnect    : Boolean;
   Protected
    /// <summary>Główna pętla wątku roboczego inicjalizująca COM, bazę danych, rejestrator i obsługę komend.</summary>
    Procedure Execute; Override;

    /// <summary>
    ///  Wykonuje pojedynczy krok odpytywania rejestratora (punkt rozszerzenia dla testów jednostkowych).
    /// </summary>
    /// <param name="Recorder">Aktywna instancja rejestratora lotu.</param>
    Procedure PollRecorder(Recorder : TFlightRecorder); Virtual;

    /// <summary>
    ///  Nawiązuje połączenie z SimConnect (punkt rozszerzenia dla testów jednostkowych).
    /// </summary>
    /// <param name="Recorder">Aktywna instancja rejestratora lotu.</param>
    Procedure ConnectRecorder(Recorder : TFlightRecorder); Virtual;
   Public
    /// <summary>
    ///  Tworzy wątek roboczy rejestratora w stanie wstrzymanym.
    /// </summary>
    /// <param name="Path">Ścieżka do bazy danych lub katalogu nagrań.</param>
    /// <param name="Root">Katalog główny aplikacji zawierający biblioteki <c>sqlite3.dll</c> i <c>SimConnect.dll</c>.</param>
    /// <param name="Plan">Opcjonalna ścieżka domyślnego pliku planu lotu (<c>.pln</c>).</param>
    /// <param name="BridgePort">Port TCP mostka <c>TRouteBridge</c> (<c>0</c> wyłącza mostek).</param>
    /// <param name="Connect"><c>True</c>, aby automatycznie łączyć się z SimConnect.</param>
    Constructor Create(Const Path, Root, Plan : String; BridgePort : Integer; Connect : Boolean = True);

    /// <summary>Bezpiecznie przerywa pętlę wątku, oczekuje na jego zakończenie i zwalnia obiekty synchronizacji.</summary>
    Destructor  Destroy; Override;

    /// <summary>
    ///  Wątkowo bezpiecznie aktualizuje interwał próbkowania i stan włączenia nagrywania.
    /// </summary>
    /// <param name="Interval">Interwał próbkowania w milisekundach.</param>
    /// <param name="Enabled"><c>True</c>, aby zezwolić na nagrywanie lotów.</param>
    Procedure   Configure(Interval : Integer; Enabled : Boolean);

    /// <summary>
    ///  Dodaje polecenie do kolejki wątku roboczego i natychmiast wybudza jego pętlę.
    /// </summary>
    /// <param name="Kind">Identyfikator polecenia.</param>
    /// <param name="Value">Opcjonalny parametr tekstowy.</param>
    /// <param name="ID">Opcjonalny parametr liczbowy.</param>
    /// <exception cref="System.SysUtils.Exception">
    ///  Zgłaszany, gdy kolejka poleceń osiągnie limit 128 oczekujących elementów.
    /// </exception>
    Procedure   Command(Const Kind : String; Const Value : String = ''; ID : Integer = 0);

    /// <summary>
    ///  Zwraca spójną, wątkowo bezpieczną migawkę bieżącego stanu wątku rejestratora.
    /// </summary>
    /// <returns>Kopia rekordu <see cref="TRecorderState"/>.</returns>
    Function    Snapshot : TRecorderState;
  End;

Implementation

 Uses
  Winapi.Windows, Winapi.ActiveX, System.IOUtils, SimConnectClientU, FlightDatabaseU, AppLogU, MetarU;

 Procedure TRecorderWorker.ConnectRecorder(Recorder : TFlightRecorder);
  Begin
   Recorder.Sim.Connect(TPath.Combine(fRoot, 'SimConnect.dll'));
  End;

 Procedure TRecorderWorker.PollRecorder(Recorder : TFlightRecorder);
  Begin
   Recorder.Tick;
  End;

 Constructor TRecorderWorker.Create(Const Path, Root, Plan : String; BridgePort : Integer; Connect : Boolean);
  Begin
   Inherited Create(True);
   fLock         := TCriticalSection.Create;
   fWake         := TEvent.Create(Nil, False, False, '');
   fCommands     := TList<TRecorderCommand>.Create;
   fPath         := Path;
   fRoot         := Root;
   fPlan         := Plan;
   fBridgePort   := BridgePort;
   fConnect      := Connect;
   fInterval     := 500;
   fEnabled      := True;
   fState.Status := Tr('Starting recorder');
  End;

 Destructor TRecorderWorker.Destroy;
  Begin
   Terminate;
   If Suspended Then
    Start;
   fWake.SetEvent;
   WaitFor;
   fCommands.Free;
   fWake.Free;
   fLock.Free;
   Inherited;
  End;

 Procedure TRecorderWorker.Configure(Interval : Integer; Enabled : Boolean);
  Begin
   fLock.Enter;
   Try
    fInterval := Interval;
    fEnabled  := Enabled;
   Finally
    fLock.Leave;
   End;
  End;

 Procedure TRecorderWorker.Command(Const Kind, Value : String; ID : Integer);
  Var
   c : TRecorderCommand;
  Begin
   c.Kind  := Kind;
   c.Value := Value;
   c.ID    := ID;
   fLock.Enter;
   Try
    If fCommands.Count >= 128 Then
     Raise Exception.Create(Tr('Recorder command queue full'));
    fCommands.Add(c);
   Finally
    fLock.Leave;
   End;
   fWake.SetEvent;
  End;

 Function TRecorderWorker.Snapshot : TRecorderState;
  Begin
   fLock.Enter;
   Try
    Result := fState;
   Finally
    fLock.Leave;
   End;
  End;

 Procedure TRecorderWorker.Execute;
  Var
   DB        : TFlightDatabase;
   r         : TFlightRecorder;
   WeatherDB : TFlightDatabase;
   Weather   : TMetarService;
   Commands  : TArray<TRecorderCommand>;
   c         : TRecorderCommand;
   State     : TRecorderState;
   Retry     : UInt64;
   HR        : HRESULT;
  Begin
   WeatherDB            := Nil;
   Weather              := Nil;
   DB                   := Nil;
   r                    := Nil;
   Retry                := 0;
   State                := Default(TRecorderState);
   State.WorkerThreadID := GetCurrentThreadId;
   State.Status         := Tr('Starting recorder');
   fLock.Enter;
   Try
    fState := State;
   Finally
    fLock.Leave;
   End;
   HR := CoInitializeEx(Nil, COINIT_MULTITHREADED);
   Try
    Try
     If Terminated Then
      Exit;
     DB := TFlightDatabase.Create(fPath, TPath.Combine(fRoot, 'sqlite3.dll'), True);
     r  := TFlightRecorder.Create(DB);
     If fBridgePort > 0 Then
      r.EnableRouteBridge(fBridgePort);
     If FileExists(fPlan) Then
      Try
       r.LoadPlanFile(fPlan);
      Except
       On E : Exception Do
        Log(1, 'Fallback PLN: ' + E.Message);
      End;
     State.Ready := True;
     While Not Terminated Do
      Begin
       fLock.Enter;
       Try
        r.IntervalMS := fInterval;
        r.Enabled    := fEnabled;
        Commands     := fCommands.ToArray;
        fCommands.Clear;
       Finally
        fLock.Leave;
       End;
       For c In Commands Do
        Try
         State.Error := '';
         If c.Kind = 'start' Then
          r.Start
         Else If c.Kind = 'stop' Then
          r.Stop
         Else If c.Kind = 'plan' Then
          r.LoadPlanFile(c.Value)
         Else If c.Kind = 'metar' Then
          If c.Value = '' Then
           r.RequestHistoricalMetar(c.ID)
          Else
           Begin
            FreeAndNil(Weather);
            FreeAndNil(WeatherDB);
            If Not FileExists(c.Value) Then
             Raise Exception.Create('Recording file missing');
            WeatherDB := TFlightDatabase.Create(c.Value, TPath.Combine(fRoot, 'sqlite3.dll'), True);
            Weather   := TMetarService.Create(WeatherDB);
            Weather.RequestHistorical(c.ID);
           End;
        Except
         On E : Exception Do
          Begin
           State.Error := E.Message;
           r.Status    := E.Message;
           Log(1, 'Recorder command: ' + E.Message);
          End;
        End;
       Try
        If fConnect And Not r.Sim.Opened And (GetTickCount64 >= Retry) Then
         Begin
          Retry := GetTickCount64 + 3000;
          Try
           ConnectRecorder(r);
           State.Error := '';
          Except
           On E : ESimConnectUnavailable Do
            Begin
             r.Status := Tr('Oczekiwanie na MSFS');
             // No active recording was touched; replay remains independent.
             State.Error := '';
            End;
          End;
         End;
        PollRecorder(r);
        If Weather <> Nil Then
         Weather.Tick;
       Except
        On E : Exception Do
         Begin
          r.Status := E.Message;
          Log(1, Tr('Recorder worker: ') + E.Message);
          State.Error := E.Message;
          DB.RecordingError;
          Try
           r.Stop;
          Except
           On X : Exception Do
            Log(0, 'Recorder stop: ' + X.Message);
          End;
          r.Sim.Disconnect;
         End;
       End;
       State.SimulatorSupported   := r.Sim.SimulatorSupported And r.Sim.Connected;
       State.UnsupportedSimulator := r.Sim.UnsupportedSimulator;
       State.Trip                 := r.Trip;
       State.Plan                 := r.PlanSummary;
       State.Status               := r.Status;
       If r.Sim.Connected Then
        State.Status := Format(Tr('MSFS: %s | lot %d | IAS %.0f | ALT %.0f'), [r.Sim.Sample.S('title'), r.Trip, r.Sim.Sample.N('airspeed_indicated'), r.Sim.Sample.N('plane_altitude')]);
       fLock.Enter;
       Try
        fState := State;
       Finally
        fLock.Leave;
       End;
       fWake.WaitFor(20);
      End;
    Except
     On E : Exception Do
      Begin
       State.Failed := True;
       State.Status := E.Message;
       State.Error  := E.Message;
       fLock.Enter;
       Try
        fState := State;
       Finally
        fLock.Leave;
       End;
       Log(0, 'Recorder worker failed: ' + E.Message);
      End;
    End;
   Finally
    Try
     Weather.Free;
     WeatherDB.Free;
     r.Free;
    Finally
     DB.Free;
     If Succeeded(HR) Then
      CoUninitialize;
    End;
   End;
  End;

End.
