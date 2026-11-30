{$StackFrames On}
/// <summary>
///  Przechowywanie i odtwarzanie przyrostowego stanu danych specyficznych dla statku powietrznego (SDK, LVar, FSHud, GSX) w formacie JSON.
/// </summary>
/// <remarks>
///  Jednostka udostępnia funkcje obliczania różnic (<see cref="JSONDelta"/>) i scalania obiektów JSON
///  (<see cref="MergeJSON"/>), wykrywania zarejestrowanych pól SDK dostawcy oraz klasę
///  <see cref="TAircraftHistory"/> odtwarzającą pełny stan JSON dla kolejnych próbek lotu.
/// </remarks>
Unit AircraftDataStoreU;

Interface

 Uses
  System.Generics.Collections, System.JSON, System.SysUtils, FireDAC.Comp.Client;

/// <summary>
///  Zwraca listę unikalnych nazw pól SDK zarejestrowanych dla wskazanego lotu i dostawcy statku powietrznego.
/// </summary>
/// <remarks>
///  Przegląda tabelę <c>trip_aircraft_data</c> w kolejności numerów próbek (<c>sample</c>),
///  uwzględniając znaczniki <c>reset_state</c> oraz bieżącego dostawcę (<c>aircraft_sdk.provider</c>).
/// </remarks>
/// <param name="DB">Otwarte połączenie FireDAC do bazy danych nagrania.</param>
/// <param name="Trip">Identyfikator lotu (<c>trip</c>) w bazie danych.</param>
/// <param name="Provider">Nazwa dostawcy SDK (porównywana bez rozróżniania wielkości liter).</param>
/// <returns>Tablica nazw pól SDK w kolejności pierwszego wystąpienia.</returns>

 Function RecordedSDKFields(DB : TFDConnection; Trip : Integer; Const Provider : String) : TArray<String>;

 /// <summary>
 ///  Oblicza rekurencyjną różnicę (deltę) pomiędzy bieżącym a poprzednim obiektem JSON.
 /// </summary>
 /// <remarks>
 ///  Klucze obecne w <paramref name="Previous"/>, a usunięte w <paramref name="Current"/> są zapisywane
 ///  jako pary z wartością <c>null</c>. Wywołujący przejmuje własność zwróconego obiektu <see cref="System.JSON.TJSONObject"/>.
 /// </remarks>
 /// <param name="Current">Bieżący stan w postaci obiektu JSON.</param>
 /// <param name="Previous">Poprzedni stan JSON lub <c>nil</c>, aby zwrócić pełną kopię <paramref name="Current"/>.</param>
 /// <returns>Nowy obiekt <see cref="System.JSON.TJSONObject"/> zawierający wyłącznie zmienione lub usunięte pola.</returns>
 Function JSONDelta(Current, Previous : TJSONObject) : TJSONObject;

 /// <summary>
 ///  Scala przyrostowe zmiany JSON z <paramref name="Delta"/> do obiektu docelowego <paramref name="State"/>.
 /// </summary>
 /// <remarks>
 ///  Zagnieżdżone obiekty <c>TJSONObject</c> są scalane rekurencyjnie; pozostałe wartości zastępują
 ///  istniejące wpisy pod tym samym kluczem.
 /// </remarks>
 /// <param name="State">Modyfikowany obiekt docelowy przechowujący bieżący stan.</param>
 /// <param name="Delta">Obiekt zawierający zmiany do zastosowania.</param>
 Procedure MergeJSON(State, Delta : TJSONObject);

 Type
  /// <summary>
  ///  Sekwencyjny odtwarzacz historii stanu JSON statku powietrznego dla pojedynczego lotu.
  /// </summary>
  /// <remarks>
  ///  Utrzymuje kursor na tabeli <c>trip_aircraft_data</c> posortowanej rosnąco według <c>sample</c>
  ///  i stopniowo scala kolejne delty przy wywołaniach <see cref="AtSample"/>.
  /// </remarks>
  TAircraftHistory = Class
   Private
    q      : TFDQuery;
    fState : TJSONObject;
   Public
    /// <summary>
    ///  Otwiera strumień historii danych statku powietrznego dla podanego lotu.
    /// </summary>
    /// <param name="DB">Otwarte połączenie FireDAC do bazy nagrania.</param>
    /// <param name="Trip">Identyfikator lotu (<c>trip</c>).</param>
    Constructor Create(DB : TFDConnection; Trip : Integer);

    /// <summary>
    ///  Zwalnia zapytanie bazodanowe oraz wewnętrzny bufor stanu JSON.
    /// </summary>
    Destructor  Destroy; Override;

    /// <summary>
    ///  Przesuwa stan historii do podanego identyfikatora próbki i zwraca skumulowany obiekt JSON.
    /// </summary>
    /// <remarks>
    ///  Zwrócony obiekt jest własnością instancji <see cref="TAircraftHistory"/> i nie powinien być zwalniany
    ///  przez wywołującego. Metoda zakłada niemalejące wartości <paramref name="ID"/> w kolejnych wywołaniach.
    /// </remarks>
    /// <param name="ID">Identyfikator próbki (<c>sample</c>), do której ma zostać zaktualizowany stan.</param>
    /// <returns>Wewnętrzny obiekt <see cref="System.JSON.TJSONObject"/> reprezentujący stan w próbce <paramref name="ID"/>.</returns>
    Function    AtSample(ID : Int64) : TJSONObject;
  End;

Implementation

 Uses
  iFlyDisplaysU;

 Function RecordedSDKFields(DB : TFDConnection; Trip : Integer; Const Provider : String) : TArray<String>;
  Var
   q       : TFDQuery;
   Root    : TJSONValue;
   SDK     : TJSONValue;
   v       : TJSONValue;
   Fields  : TJSONValue;
   Pair    : TJSONPair;
   Current : String;
   Names   : TList<String>;
   Seen    : TDictionary<String, Boolean>;
  Begin
   Result := Nil;
   q      := TFDQuery.Create(Nil);
   Names  := TList<String>.Create;
   Seen   := TDictionary<String, Boolean>.Create;
   Try
    q.Connection := DB;
    q.Open('select reset_state,payload from trip_aircraft_data where trip=:t order by sample', [Trip]);
    Current := '';
    While Not q.Eof Do
     Begin
      If q.FieldByName('reset_state').AsInteger <> 0 Then
       Current := '';
      Root     := TJSONObject.ParseJSONValue(q.FieldByName('payload').AsString);
      Try
       If Root Is TJSONObject Then
        Begin
         SDK := TJSONObject(Root).GetValue('aircraft_sdk');
         If SDK Is TJSONNull Then
          Current := ''
         Else If SDK Is TJSONObject Then
          Begin
           v := TJSONObject(SDK).GetValue('provider');
           If v <> Nil Then
            Current := v.Value;
           Fields   := TJSONObject(SDK).GetValue('fields');
           If SameText(Current, Provider) And (Fields Is TJSONObject) Then
            For Pair In TJSONObject(Fields) Do
             If Not Seen.ContainsKey(Pair.JsonString.Value) Then
              Begin
               Seen.Add(Pair.JsonString.Value, True);
               Names.Add(Pair.JsonString.Value);
              End;
          End;
        End;
      Finally
       Root.Free;
      End;
      q.Next;
     End;
    Result := Names.ToArray;
   Finally
    Seen.Free;
    Names.Free;
    q.Free;
   End;
  End;

 Function JSONDelta(Current, Previous : TJSONObject) : TJSONObject;
  Var
   p     : TJSONPair;
   Old   : TJSONValue;
   Child : TJSONObject;
  Begin
   Result := TJSONObject.Create;
   If Previous <> Nil Then
    For p In Previous Do
     If Current.GetValue(p.JsonString.Value) = Nil Then
      Result.AddPair(p.JsonString.Value, TJSONNull.Create);
   For p In Current Do
    Begin
     Old := Nil;
     If Previous <> Nil Then
      Old := Previous.GetValue(p.JsonString.Value);
     If (p.JsonValue Is TJSONObject) And (Old Is TJSONObject) Then
      Begin
       Child := JSONDelta(TJSONObject(p.JsonValue), TJSONObject(Old));
       If Child.Count = 0 Then
        Child.Free
       Else
        Result.AddPair(p.JsonString.Value, Child);
      End
     Else If (Old = Nil) Or (Old.ToJSON <> p.JsonValue.ToJSON) Then
      Result.AddPair(p.JsonString.Value, TJSONObject.ParseJSONValue(p.JsonValue.ToJSON));
    End;
  End;

 Procedure MergeJSON(State, Delta : TJSONObject);
  Var
   p   : TJSONPair;
   Old : TJSONValue;
  Begin
   For p In Delta Do
    Begin
     Old := State.GetValue(p.JsonString.Value);
     If (Old Is TJSONObject) And (p.JsonValue Is TJSONObject) Then
      MergeJSON(TJSONObject(Old), TJSONObject(p.JsonValue))
     Else
      Begin
       State.RemovePair(p.JsonString.Value).Free;
       State.AddPair(p.JsonString.Value, TJSONObject.ParseJSONValue(p.JsonValue.ToJSON));
      End;
    End;
  End;

 Constructor TAircraftHistory.Create(DB : TFDConnection; Trip : Integer);
  Begin
   Inherited Create;
   fState       := TJSONObject.Create;
   q            := TFDQuery.Create(Nil);
   q.Connection := DB;
   q.Open('select sample,reset_state,payload from trip_aircraft_data where trip=:t order by sample', [Trip]);
  End;

 Destructor TAircraftHistory.Destroy;
  Begin
   q.Free;
   fState.Free;
   Inherited;
  End;

 Function TAircraftHistory.AtSample(ID : Int64) : TJSONObject;
  Var
   d   : TJSONObject;
   SDK : TJSONObject;
   v   : TJSONValue;
  Begin
   While Not q.Eof And (q.FieldByName('sample').AsLargeInt <= ID) Do
    Begin
     If q.FieldByName('reset_state').AsInteger <> 0 Then
      Begin
       fState.Free;
       fState := TJSONObject.Create;
      End;
     d := TJSONObject.ParseJSONValue(q.FieldByName('payload').AsString) As TJSONObject;
     Try
      If d <> Nil Then
       MergeJSON(fState, d);
     Finally
      d.Free;
     End;
     q.Next;
    End;
   Result := TJSONObject.ParseJSONValue(fState.ToJSON) As TJSONObject;
   v      := Result.GetValue('aircraft_sdk');
   If v Is TJSONObject Then
    Begin
     SDK := TJSONObject(v);
     If (SDK.GetValue('provider') <> Nil) And (SDK.GetValue('provider').Value = 'iFly737MAX') Then
      Begin
       v := SDK.GetValue('fields');
       If v Is TJSONObject Then
        AssembleIFlyDisplays(TJSONObject(v));
      End;
    End;
  End;

End.
