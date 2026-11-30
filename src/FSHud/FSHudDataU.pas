{$StackFrames On}
/// <summary>Zapis komunikatów FSHud do bazy danych lotów, budowanie migawek radia/transpondera oraz kontekstu do analizy lotu.</summary>
Unit FSHudDataU;

Interface

 Uses
  System.SysUtils, System.JSON, System.Generics.Collections, FireDAC.Comp.Client,
  FSHudClientU;

 Const
  /// <summary>Liczba pól telemetrii wyodrębnianych do migawki <see cref="TFSHudData.Snapshot"/>.</summary>
  FSHudFieldCount = 3;
/// <summary>Nazwy pól radiowych i transpondera publikowanych w migawce FSHud.</summary>
  FSHudFields : Array [0..2] Of String = ('COM1_selected_MHz', 'COM2_selected_MHz', 'squawk_display');

 Type
  /// <summary>Zarządza bieżącym stanem danych FSHud, deduplikuje komunikaty i utrwala je w tabeli <c>trip_fshud_messages</c>.</summary>
  TFSHudData = Class
   Private
    fClient : TFSHudClient;
    fLast   : TDictionary<String, String>;
    fTimes  : TDictionary<String, String>;
    fTrip   : Integer;
    Procedure WriteMessage(DB : TFDConnection; Trip : Integer; Const SimUTC : String; Const m : TFSHudMessage);
   Public
    /// <summary>Tworzy menedżer danych FSHud i opcjonalnie uruchamia wątek klienta WebSocket.</summary>
    /// <param name="Connect">Gdy <c>True</c> (domyślnie), uruchamia połączenie z lokalnym panelem FSHud; <c>False</c> dla trybu testowego offline.</param>
    Constructor Create(Connect : Boolean = True);
    /// <summary>Zatrzymuje klienta WebSocket i zwalnia słowniki ostatnio odebranych komunikatów.</summary>
    Destructor  Destroy; Override;
    /// <summary>Rejestruje początek nowego lotu (trip), zapisując w bazie ostatni znany stan wszystkich buforowanych typów komunikatów.</summary>
    /// <param name="DB">Połączenie FireDAC do bazy danych lotów.</param>
    /// <param name="Trip">Identyfikator nowego lotu.</param>
    /// <param name="SimUTC">Bieżący czas UTC symulatora.</param>
    Procedure   BeginTrip(DB : TFDConnection; Trip : Integer; Const SimUTC : String);
    /// <summary>Odbiera nowe komunikaty z klienta WebSocket, zapisuje zmiany w bazie i czyści bufor po utracie połączenia.</summary>
    /// <param name="DB">Połączenie FireDAC do bazy danych lotów.</param>
    /// <param name="Trip">Identyfikator bieżącego lotu.</param>
    /// <param name="SimUTC">Bieżący czas UTC symulatora.</param>
    Procedure   Tick(DB : TFDConnection; Trip : Integer; Const SimUTC : String);
    /// <summary>Przetwarza przekazaną tablicę komunikatów FSHud, pomijając nieobsługiwane typy oraz niezmienione ładunki.</summary>
    /// <param name="DB">Połączenie FireDAC do bazy danych lotów.</param>
    /// <param name="Trip">Identyfikator bieżącego lotu.</param>
    /// <param name="SimUTC">Bieżący czas UTC symulatora.</param>
    /// <param name="Messages">Tablica komunikatów do zastosowania.</param>
    Procedure   Apply(DB : TFDConnection; Trip : Integer; Const SimUTC : String; Const Messages : TArray<TFSHudMessage>);
    /// <summary>Buduje obiekt JSON ze statusem połączenia FSHud oraz wyodrębnionymi polami COM1, COM2 i Squawk.</summary>
    /// <returns>Nowo utworzony obiekt <c>TJSONObject</c>, za którego zwolnienie odpowiada wywołujący.</returns>
    Function    Snapshot : TJSONObject;
  End;

/// <summary>Buduje kontekst JSON z najnowszymi komunikatami FSHud (po jednym na typ) odebranymi przed wskazanym czasem zegarowym UTC.</summary>
/// <param name="DB">Połączenie FireDAC do bazy danych lotów.</param>
/// <param name="Trip">Identyfikator lotu (trip).</param>
/// <param name="CapturedUTC">Graniczny czas zegarowy UTC w formacie ISO 8601.</param>
/// <returns>Nowo utworzony obiekt <c>TJSONObject</c> z sekcją <c>messages</c> (limit łącznego rozmiaru ładunków 64 KiB).</returns>

 Function FSHudContext(DB : TFDConnection; Trip : Integer; Const CapturedUTC : String) : TJSONObject;

Implementation

 Uses
  Data.DB;

 Function FSHudContext(DB : TFDConnection; Trip : Integer; Const CapturedUTC : String) : TJSONObject;
  Var
   q        : TFDQuery;
   Seen     : TDictionary<String, Boolean>;
   Messages : TJSONObject;
   Item     : TJSONObject;
   Kind     : String;
   Payload  : String;
   Size     : Integer;
  Begin
   Result   := TJSONObject.Create;
   Messages := TJSONObject.Create;
   Result.AddPair('messages', Messages);
   Result.AddPair('selection', 'latest received per message type before contact wall-clock UTC; simulation clock is independent');
   If CapturedUTC = '' Then
    Begin
     Result.AddPair('reason', 'No wall-clock contact timestamp in this legacy recording');
     Exit;
    End;
   q    := TFDQuery.Create(Nil);
   Seen := TDictionary<String, Boolean>.Create;
   Size := 0;
   Try
    q.Connection := DB;
    q.Open('select m.message_type,m.payload,m.captured_utc,m.sim_utc from trip_fshud_messages m join ' + '(select message_type,max(id) id from trip_fshud_messages where trip=:t and captured_utc<=:c group by message_type) last on m.id=last.id order by m.id desc', [Trip, CapturedUTC]);
    While Not q.Eof And (Seen.Count < 9) Do
     Begin
      Kind := q.FieldByName('message_type').AsString;
      If Not Seen.ContainsKey(Kind) Then
       Begin
        Seen.Add(Kind, True);
        Payload := q.FieldByName('payload').AsString;
        If Size + Length(Payload) <= 65536 Then
         Begin
          Inc(Size, Length(Payload));
          Item := TJSONObject.Create;
          Messages.AddPair(Kind, Item);
          Item.AddPair('captured_utc', q.FieldByName('captured_utc').AsString);
          Item.AddPair('sim_utc', q.FieldByName('sim_utc').AsString);
          Item.AddPair('data', TJSONObject.ParseJSONValue(Payload));
         End
        Else
         Result.AddPair('omitted_' + Kind, 'Payload exceeds analysis excerpt limit; full data remains in the flight database');
       End;
      q.Next;
     End;
   Finally
    Seen.Free;
    q.Free;
   End;
  End;

 Constructor TFSHudData.Create(Connect : Boolean);
  Begin
   Inherited Create;
   fLast  := TDictionary<String, String>.Create;
   fTimes := TDictionary<String, String>.Create;
   If Connect Then
    Begin
     fClient := TFSHudClient.Create;
     fClient.Start;
    End;
  End;

 Destructor TFSHudData.Destroy;
  Begin
   fClient.Free;
   fTimes.Free;
   fLast.Free;
   Inherited;
  End;

 Procedure TFSHudData.WriteMessage(DB : TFDConnection; Trip : Integer; Const SimUTC : String; Const m : TFSHudMessage);
  Begin
   If (DB <> Nil) And (Trip > 0) Then
    DB.ExecSQL('insert into trip_fshud_messages(trip,captured_utc,sim_utc,message_type,payload) values(:t,:c,:s,:k,:p)', [Trip, m.CapturedUTC, SimUTC, m.Kind, m.Payload]);
  End;

 Procedure TFSHudData.BeginTrip(DB : TFDConnection; Trip : Integer; Const SimUTC : String);
  Var
   Pair : TPair<String, String>;
   m    : TFSHudMessage;
  Begin
   If fTrip = Trip Then
    Exit;
   fTrip := Trip;
   For Pair In fLast Do
    Begin
     m.Kind        := Pair.Key;
     m.Payload     := Pair.Value;
     m.CapturedUTC := fTimes[Pair.Key];
     WriteMessage(DB, Trip, SimUTC, m);
    End;
  End;

 Procedure TFSHudData.Apply(DB : TFDConnection; Trip : Integer; Const SimUTC : String; Const Messages : TArray<TFSHudMessage>);
  Var
   m        : TFSHudMessage;
   Previous : String;
  Begin
   BeginTrip(DB, Trip, SimUTC);
   For m In Messages Do
    Begin
     If Not RecordFSHudKind(m.Kind) Then
      Continue;
     If fLast.TryGetValue(m.Kind, Previous) And (Previous = m.Payload) Then
      Continue;
     fLast.AddOrSetValue(m.Kind, m.Payload);
     fTimes.AddOrSetValue(m.Kind, m.CapturedUTC);
     WriteMessage(DB, Trip, SimUTC, m);
    End;
  End;

 Procedure TFSHudData.Tick(DB : TFDConnection; Trip : Integer; Const SimUTC : String);
  Begin
   If fClient = Nil Then
    Exit;
   Apply(DB, Trip, SimUTC, fClient.Take);
   If fClient.GetStatus <> 'connected' Then
    Begin
     fLast.Clear;
     fTimes.Clear;
    End;
  End;

 Function TFSHudData.Snapshot : TJSONObject;
  Var
   Item    : TJSONObject;
   Fields  : TJSONObject;
   v       : TJSONValue;
   Leaf    : TJSONValue;
   Payload : String;
   Part    : String;
   Path    : String;
   i       : Integer;
   j       : Integer;
   Digit   : Integer;
   Squawk  : Integer;
   n       : Double;
   FS      : TFormatSettings;
   Valid   : Boolean;

   Procedure Number(Const Name : String; Value : Double);
    Begin
     Fields.RemovePair(Name).Free;
     Fields.AddPair(Name, TJSONNumber.Create(Value));
    End;

  Begin
   Result := TJSONObject.Create;
   Result.AddPair('source', 'FSHud local panel WebSocket - unofficial read-only integration');
   If fClient = Nil Then
    Result.AddPair('status', 'offline_test')
   Else If fClient.GetStatus = 'connected' Then
    Result.AddPair('status', 'connected')
   Else
    Result.AddPair('status', 'unavailable');
   Fields := TJSONObject.Create;
   Result.AddPair('fields', Fields);
   For i := 0 To High(FSHudFields) Do
    Fields.AddPair(FSHudFields[i], TJSONNull.Create);
   If (fClient <> Nil) And (fClient.GetStatus <> 'connected') Then
    Exit;
   FS                   := TFormatSettings.Create;
   FS.DecimalSeparator  := '.';
   FS.ThousandSeparator := #0;
   If fLast.TryGetValue('RadioPanelData', Payload) Then
    Begin
     v := TJSONObject.ParseJSONValue(Payload);
     Try
      For i := 0 To 1 Do
       Begin
        If i = 0 Then
         Path := 'PanelRadioStates.Com1.SelectedFrequency'
        Else
         Path := 'PanelRadioStates.Com2.SelectedFrequency';
        Leaf  := v;
        For Part In Path.Split(['.']) Do
         Begin
          If Not(Leaf Is TJSONObject) Then
           Begin
            Leaf := Nil;
            Break;
           End;
          Leaf := TJSONObject(Leaf).GetValue(Part);
         End;
        If (Leaf <> Nil) And TryStrToFloat(Leaf.Value, n, FS) And (n >= 100) And (n < 200) Then
         Number(FSHudFields[i], n);
       End;
     Finally
      v.Free;
     End;
    End;
   If fLast.TryGetValue('UserAircraftDetailsMessage', Payload) Then
    Begin
     v := TJSONObject.ParseJSONValue(Payload);
     Try
      Leaf := Nil;
      If v Is TJSONObject Then
       Leaf  := TJSONObject(v).GetValue('UserAircraftDetails');
      Squawk := 0;
      Valid  := Leaf Is TJSONObject;
      If Valid Then
       For j := 0 To 3 Do
        Begin
         Item    := TJSONObject(Leaf);
         Payload := '';
         If Item.GetValue('SquawkCode' + IntToStr(j)) <> Nil Then
          Payload := Item.GetValue('SquawkCode' + IntToStr(j)).Value;
         If Not TryStrToInt(Payload, Digit) Or (Digit < 0) Or (Digit > 7) Then
          Valid := False
         Else
          Squawk := Squawk * 10 + Digit;
        End;
      If Valid Then
       Number(FSHudFields[2], Squawk);
     Finally
      v.Free;
     End;
    End;
  End;

End.
