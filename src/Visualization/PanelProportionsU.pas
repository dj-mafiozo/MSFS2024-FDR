/// <summary>
/// Zarządza proporcjonalnym skalowaniem paneli wyrównanych w kontenerach VCL
/// podczas zmiany rozmiaru okna głównego z zachowaniem minimalnych wymiarów.
/// </summary>
Unit PanelProportionsU;

Interface

 Uses
  System.Classes, System.Generics.Collections, Vcl.Controls, Vcl.ExtCtrls;

 Type
  /// <summary>
  /// Konfiguracja i zapisana proporcja pojedynczego panelu zarządzanego przez <see cref="TPanelProportions"/>.
  /// </summary>
  TPanelRatio = Class
   /// <summary>Zarządzana kontrolka (panel).</summary>
   Control : TWinControl;
   /// <summary>Kontener nadrzędny kontrolki w chwili rejestracji.</summary>
   Parent : TWinControl;
   /// <summary>Kierunek skalowania: <c>True</c> dla szerokości (<c>alLeft</c>/<c>alRight</c>), <c>False</c> dla wysokości (<c>alTop</c>/<c>alBottom</c>).</summary>
   Horizontal : Boolean;
   /// <summary>Czy proporcja ma obowiązywać wyłącznie wtedy, gdy w panelu zadokowano co najmniej jednego klienta.</summary>
   DockOnly : Boolean;
   /// <summary>Zapamiętany udział (0..1) w dostępnym wymiarze kontenera.</summary>
   Ratio : Double;
   /// <summary>Minimalny wymiar panelu w pikselach.</summary>
   Minimum : Integer;
   /// <summary>Minimalny wymiar pozostawiany dla reszty (obszaru centralnego) w pikselach.</summary>
   Rest : Integer;
  End;

/// <summary>
/// Menedżer zapamiętujący i odtwarzający proporcje paneli bocznych i dolnych/górnych przy zmianie rozmiaru formularza.
/// </summary>

  TPanelProportions = Class
   Private
    fItems    : TObjectList<TPanelRatio>;
    fApplying : Boolean;
    Function Active   (e : TPanelRatio)                            : Boolean;
    Function Available(Parent : TWinControl; Horizontal : Boolean) : Integer;
   Public
    /// <summary>
    /// Tworzy pusty menedżer proporcji paneli.
    /// </summary>
    Constructor Create;
    /// <summary>
    /// Zwalnia listę wpisów <see cref="TPanelRatio"/>.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Rejestruje panel do proporcjonalnego zarządzania rozmiarem.
    /// </summary>
    /// <param name="Control">Panel do zarządzania.</param>
    /// <param name="Horizontal"><c>True</c> dla paneli poziomych (<c>alLeft</c>/<c>alRight</c>), <c>False</c> dla pionowych.</param>
    /// <param name="Minimum">Minimalny wymiar panelu w pikselach.</param>
    /// <param name="Rest">Minimalny wymiar rezerwowany dla pozostałej części kontenera.</param>
    /// <param name="DockOnly">Jeśli <c>True</c>, panel jest skalowany tylko gdy ma zadokowanych klientów.</param>
    Procedure   Add(Control : TWinControl; Horizontal : Boolean; Minimum, Rest : Integer; DockOnly : Boolean = False);
    /// <summary>
    /// Zapisuje bieżące proporcje wszystkich aktywnych paneli należących do wskazanego kontenera i osi.
    /// </summary>
    /// <param name="Parent">Kontener nadrzędny grupy paneli.</param>
    /// <param name="Horizontal">Oś grupy (<c>True</c> = pozioma, <c>False</c> = pionowa).</param>
    Procedure   CaptureGroup(Parent : TWinControl; Horizontal : Boolean);
    /// <summary>
    /// Zapisuje bieżące proporcje wszystkich aktywnych zarejestrowanych paneli.
    /// </summary>
    Procedure   Capture;
    /// <summary>
    /// Przelicza i ustawia wymiary wszystkich aktywnych paneli na podstawie zapamiętanych proporcji i ograniczeń.
    /// </summary>
    Procedure   Apply;
  End;

Implementation

 Uses
  System.Math;

 Constructor TPanelProportions.Create;
  Begin
   Inherited;
   fItems := TObjectList<TPanelRatio>.Create(True);
  End;

 Destructor TPanelProportions.Destroy;
  Begin
   fItems.Free;
   Inherited;
  End;

 Function TPanelProportions.Active(e : TPanelRatio) : Boolean;
  Begin
   Result := (e.Control.Parent = e.Parent) And e.Control.Visible And ((e.Horizontal And (e.Control.Align In [alLeft, alRight])) Or (Not e.Horizontal And (e.Control.Align In [alTop, alBottom]))) And (Not e.DockOnly Or (e.Control.DockClientCount > 0));
  End;

 Function TPanelProportions.Available(Parent : TWinControl; Horizontal : Boolean) : Integer;
  Var
   i       : Integer;
   c       : TControl;
   e       : TPanelRatio;
   Managed : Boolean;
  Begin
   If Horizontal Then
    Result := Parent.ClientWidth
   Else
    Result := Parent.ClientHeight;
   For i   := 0 To Parent.ControlCount - 1 Do
    Begin
     c := Parent.Controls[i];
     If Not c.Visible Then
      Continue;
     If (Horizontal And Not(c.Align In [alLeft, alRight])) Or (Not Horizontal And Not(c.Align In [alTop, alBottom])) Then
      Continue;
     Managed := False;
     For e In fItems Do
      If (e.Control = c) And Active(e) Then
       Begin
        Managed := True;
        Break;
       End;
     If Not Managed Then
      If Horizontal Then
       Dec(Result, c.Width)
      Else
       Dec(Result, c.Height);
    End;
   Result := Max(0, Result);
  End;

 Procedure TPanelProportions.Add(Control : TWinControl; Horizontal : Boolean; Minimum, Rest : Integer; DockOnly : Boolean);
  Var
   e : TPanelRatio;
  Begin
   e            := TPanelRatio.Create;
   e.Control    := Control;
   e.Parent     := Control.Parent;
   e.Horizontal := Horizontal;
   e.Minimum    := Minimum;
   e.Rest       := Rest;
   e.DockOnly   := DockOnly;
   e.Ratio      := 0.25;
   fItems.Add(e);
  End;

 Procedure TPanelProportions.CaptureGroup(Parent : TWinControl; Horizontal : Boolean);
  Var
   e : TPanelRatio;
   n : Integer;
  Begin
   If fApplying Then
    Exit;
   n := Available(Parent, Horizontal);
   If n <= 0 Then
    Exit;
   For e In fItems Do
    If (e.Parent = Parent) And (e.Horizontal = Horizontal) And Active(e) Then
     If Horizontal Then
      e.Ratio := e.Control.Width / n
     Else
      e.Ratio := e.Control.Height / n;
  End;

 Procedure TPanelProportions.Capture;
  Var
   e : TPanelRatio;
   n : Integer;
  Begin
   If fApplying Then
    Exit;
   For e In fItems Do
    If Active(e) Then
     Begin
      n := Available(e.Parent, e.Horizontal);
      If n > 0 Then
       If e.Horizontal Then
        e.Ratio := e.Control.Width / n
       Else
        e.Ratio := e.Control.Height / n;
     End;
  End;

 Procedure TPanelProportions.Apply;
  Var
   e       : TPanelRatio;
   p       : TPanelRatio;
   i       : Integer;
   j       : Integer;
   n       : Integer;
   Budget  : Integer;
   Minimum : Integer;
   Extra   : Integer;
   Want    : Integer;
   Size    : Integer;
   Used    : Integer;
   MinRest : Integer;
   Seen    : Boolean;
   f       : Double;
  Begin
   If fApplying Then
    Exit;
   fApplying := True;
   Try
    For i := 0 To fItems.Count - 1 Do
     Begin
      e     := fItems[i];
      Seen  := False;
      For j := 0 To i - 1 Do
       If (fItems[j].Parent = e.Parent) And (fItems[j].Horizontal = e.Horizontal) Then
        Seen := True;
      If Seen Then
       Continue;
      n := Available(e.Parent, e.Horizontal);
      If n <= 0 Then
       Continue;
      Minimum := 0;
      Extra   := 0;
      MinRest := 0;
      For p In fItems Do
       If (p.Parent = e.Parent) And (p.Horizontal = e.Horizontal) And Active(p) Then
        Begin
         Inc(Minimum, p.Minimum);
         MinRest := Max(MinRest, p.Rest);
         Inc(Extra, Max(0, Round(p.Ratio * n) - p.Minimum));
        End;
      Budget := Max(0, n - MinRest);
      Used   := 0;
      f      := 1;
      If Extra > 0 Then
       f := Min(1.0, Max(0, Budget - Minimum) / Extra);
      e.Parent.DisableAlign;
      Try
       For p In fItems Do
        If (p.Parent = e.Parent) And (p.Horizontal = e.Horizontal) And Active(p) Then
         Begin
          Want := Max(0, Round(p.Ratio * n) - p.Minimum);
          If Minimum > Budget Then
           Size := Floor(p.Minimum * Budget / Max(1, Minimum))
          Else
           Size := p.Minimum + Floor(Want * f);
          Size  := EnsureRange(Size, 0, Max(0, Budget - Used));
          Inc(Used, Size);
          If p.Horizontal Then
           p.Control.Width := Size
          Else
           p.Control.Height := Size;
         End;
      Finally
       e.Parent.EnableAlign;
      End;
     End;
   Finally
    fApplying := False;
   End;
  End;

End.
