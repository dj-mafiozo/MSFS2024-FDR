{$StackFrames On}
/// <summary>
///  Dwustopniowy filtr tłumienia szumu zdarzeń kokpitu (szybkie i wolne powtórzenia) z mechanizmem wycofywania.
/// </summary>
/// <remarks>
///  Chroni dziennik zdarzeń lotu przed zalewaniem powtarzającymi się zdarzeniami SimConnect
///  (np. przytrzymane przyciski lub pętle w dodatkach). Zdarzenia <c>FLAPS_INCR</c> i <c>FLAPS_DECR</c>
///  są przepuszczane natychmiast bez tłumienia.
/// </remarks>
Unit EventFilterU;

Interface

 Uses
  System.SysUtils, System.Generics.Collections;

 Type
  /// <summary>
  ///  Pojedyncze wystąpienie zdarzenia kokpitu wraz z identyfikatorem lotu i znacznikami czasu.
  /// </summary>
  TOccurrence = Record
   /// <summary>Identyfikator lotu, w którym wystąpiło zdarzenie.</summary>
   Trip : Integer;
   /// <summary>Znacznik czasu UTC (ISO 8601).</summary>
   Zulu : String;
   /// <summary>Znacznik czasu lokalnego (ISO 8601).</summary>
   Local : String;
  End;

/// <summary>
///  Wpis niedawno zatwierdzonego zdarzenia używany do wykrywania serii w oknie 5-sekundowym i ich wycofywania.
/// </summary>

  TRecent = Record
   /// <summary>Numer sekwencyjny przypisany zdarzeniu podczas zatwierdzania.</summary>
   Seq : Int64;
   /// <summary>Wartość licznika czasu (<c>GetTickCount64</c>) w momencie zatwierdzenia.</summary>
   Tick : UInt64;
  End;

/// <summary>
///  Stan filtrowania dla pojedynczej nazwy zdarzenia kokpitu.
/// </summary>

  TEventState = Class
   /// <summary>Bufor zdarzeń oczekujących w szybkim oknie 500 ms.</summary>
   Pending : TList<TOccurrence>;
   /// <summary>Lista zdarzeń zatwierdzonych w wolnym oknie 5000 ms (do ewentualnego wycofania).</summary>
   Recent : TList<TRecent>;
   /// <summary>Znacznik czasu ostatniego zdarzenia w oknie szybkim (ms).</summary>
   FastLast : UInt64;
   /// <summary>Znacznik czasu ostatniego zdarzenia w oknie wolnym (ms).</summary>
   SlowLast : UInt64;
   /// <summary>Flaga aktywnego tłumienia szybkiej serii (&gt;= 3 zdarzenia w 500 ms).</summary>
   FastSuppressed : Boolean;
   /// <summary>Flaga aktywnego tłumienia wolnej serii (&gt;= 3 zatwierdzenia w 5000 ms).</summary>
   SlowSuppressed : Boolean;

   /// <summary>Inicjalizuje listy <see cref="Pending"/> oraz <see cref="Recent"/>.</summary>
   Constructor Create;

   /// <summary>Zwalnia wewnętrzne listy stanu zdarzenia.</summary>
   Destructor  Destroy; Override;
  End;

/// <summary>
///  Zdarzenie wywoływane w chwili zatwierdzenia przefiltrowanego zdarzenia kokpitu do zapisu.
/// </summary>
/// <param name="Name">Nazwa zdarzenia kokpitu.</param>
/// <param name="Occurrence">Dane wystąpienia zdarzenia.</param>
/// <param name="Seq">Unikalny, rosnący numer sekwencyjny zdarzenia.</param>

  TCommitEvent = Procedure(Const Name : String; Const Occurrence : TOccurrence; Seq : Int64) Of Object;

/// <summary>
///  Zdarzenie wywoływane w celu wycofania wcześniej zatwierdzonego zdarzenia po wykryciu powtarzającej się serii.
/// </summary>
/// <param name="Seq">Numer sekwencyjny zdarzenia do usunięcia.</param>

  TRetractEvent = Procedure(Seq : Int64) Of Object;

/// <summary>
///  Filtr zdarzeń kokpitu zarządzający buforowaniem, zatwierdzaniem i wycofywaniem powtarzających się zdarzeń.
/// </summary>

  TEventFilter = Class
   Private
    fStates : TObjectDictionary<String, TEventState>;
    fSeq    : Int64;
    Procedure CommitSlow(Const Name : String; s : TEventState; Const o : TOccurrence; Tick : UInt64);
   Public
    /// <summary>Callback wywoływany przy zatwierdzaniu zdarzenia.</summary>
    OnCommit : TCommitEvent;
    /// <summary>Callback wywoływany przy wycofywaniu wcześniej zatwierdzonego zdarzenia.</summary>
    OnRetract : TRetractEvent;

    /// <summary>
    ///  Tworzy filtr zdarzeń z podaną początkową wartością licznika sekwencji.
    /// </summary>
    /// <param name="StartSeq">Ostatni użyty numer sekwencyjny (pierwsze nowe zdarzenie otrzyma <c>StartSeq + 1</c>).</param>
    Constructor Create(StartSeq : Int64);

    /// <summary>Zwalnia słownik stanów zdarzeń.</summary>
    Destructor  Destroy; Override;

    /// <summary>
    ///  Dodaje wystąpienie zdarzenia kokpitu do filtra.
    /// </summary>
    /// <param name="Name">Nazwa zdarzenia SimConnect.</param>
    /// <param name="o">Metadane wystąpienia (lot i znaczniki czasu).</param>
    /// <param name="Tick">Bieżący czas monotoniczny w milisekundach (np. <c>GetTickCount64</c>).</param>
    Procedure   Add(Const Name : String; Const o : TOccurrence; Tick : UInt64);

    /// <summary>
    ///  Opróżnia wygasłe (starsze niż 500 ms) lub wszystkie oczekujące bufory zdarzeń.
    /// </summary>
    /// <param name="Tick">Bieżący czas monotoniczny w milisekundach.</param>
    /// <param name="All"><c>True</c>, aby wymusić opróżnienie i wyczyszczenie wszystkich stanów (np. przy końcu lotu).</param>
    Procedure   Flush(Tick : UInt64; All : Boolean = False);
  End;

Implementation

 Constructor TEventState.Create;
  Begin
   Inherited;
   Pending := TList<TOccurrence>.Create;
   Recent  := TList<TRecent>.Create;
  End;

 Destructor TEventState.Destroy;
  Begin
   Pending.Free;
   Recent.Free;
   Inherited;
  End;

 Constructor TEventFilter.Create(StartSeq : Int64);
  Begin
   Inherited Create;
   fStates := TObjectDictionary<String, TEventState>.Create([doOwnsValues]);
   fSeq    := StartSeq;
  End;

 Destructor TEventFilter.Destroy;
  Begin
   fStates.Free;
   Inherited;
  End;

 Procedure TEventFilter.CommitSlow(Const Name : String; s : TEventState; Const o : TOccurrence; Tick : UInt64);
  Var
   r : TRecent;
  Begin
   If s.SlowSuppressed And (Tick - s.SlowLast < 5000) Then
    Begin
     s.SlowLast := Tick;
     Exit;
    End;
   If Tick - s.SlowLast >= 5000 Then
    Begin
     s.Recent.Clear;
     s.SlowSuppressed := False;
    End;
   While (s.Recent.Count > 0) And (Tick - s.Recent[0].Tick >= 5000) Do
    s.Recent.Delete(0);
   s.SlowLast := Tick;
   Inc(fSeq);
   r.Seq  := fSeq;
   r.Tick := Tick;
   s.Recent.Add(r);
   If Assigned(OnCommit) Then
    OnCommit(Name, o, fSeq);
   If s.Recent.Count >= 3 Then
    Begin
     For r In s.Recent Do
      If Assigned(OnRetract) Then
       OnRetract(r.Seq);
     s.Recent.Clear;
     s.SlowSuppressed := True;
    End;
  End;

 Procedure TEventFilter.Add(Const Name : String; Const o : TOccurrence; Tick : UInt64);
  Var
   s : TEventState;
  Begin
   If (Name = 'FLAPS_INCR') Or (Name = 'FLAPS_DECR') Then
    Begin
     Inc(fSeq);
     If Assigned(OnCommit) Then
      OnCommit(Name, o, fSeq);
     Exit;
    End;
   Flush(Tick);
   If Not fStates.TryGetValue(Name, s) Then
    Begin
     s := TEventState.Create;
     fStates.Add(Name, s);
    End;
   If s.FastSuppressed And (Tick - s.FastLast < 500) Then
    Begin
     s.FastLast := Tick;
     Exit;
    End;
   If Tick - s.FastLast >= 500 Then
    s.FastSuppressed := False;
   s.FastLast        := Tick;
   s.Pending.Add(o);
   If s.Pending.Count >= 3 Then
    Begin
     s.Pending.Clear;
     s.FastSuppressed := True;
    End;
  End;

 Procedure TEventFilter.Flush(Tick : UInt64; All : Boolean);
  Var
   Pair : TPair<String, TEventState>;
   o    : TOccurrence;
  Begin
   For Pair In fStates Do
    If All Or (Tick - Pair.Value.FastLast >= 500) Then
     Begin
      If Not Pair.Value.FastSuppressed Then
       For o In Pair.Value.Pending Do
        CommitSlow(Pair.Key, Pair.Value, o, Tick);
      Pair.Value.Pending.Clear;
      Pair.Value.FastSuppressed := False;
     End;
   If All Then
    fStates.Clear;
  End;

End.
