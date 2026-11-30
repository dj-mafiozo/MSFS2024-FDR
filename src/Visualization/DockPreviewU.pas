/// <summary>
/// Zapewnia nowoczesny podgląd ramki dokowania VCL realizowany za pomocą półprzezroczystego okna
/// warstwowego zamiast domyślnego rysowania XOR po pulpicie.
/// </summary>
Unit DockPreviewU;

Interface

 Uses
  Winapi.Windows, System.Types, Vcl.Controls;

 Type
  /// <summary>
  /// Obiekt przeciągania i dokowania VCL zastępujący domyślną ramkę XOR rzeczywistym oknem
  /// warstwowym (<c>WS_EX_LAYERED</c>) z wyciętym wnętrzem.
  /// </summary>
  /// <remarks>
  /// Protokół dokowania VCL pozostaje niezmieniony; nadpisane są wyłącznie metody rysowania
  /// i ukrywania obrazu podglądu.
  /// </remarks>
  // The docking protocol remains VCL's; only its desktop XOR image is replaced.
  TWindowDragDockObject = Class(TDragDockObjectEx)
   Private
    fPreview : HWND;
   Protected
    /// <summary>
    /// Tworzy (w razie potrzeby) i pozycjonuje półprzezroczyste okno ramki podglądu w obszarze <c>DockRect</c>.
    /// </summary>
    Procedure DrawDragDockImage; Override;
    /// <summary>
    /// Ukrywa okno podglądu dokowania.
    /// </summary>
    Procedure EraseDragDockImage; Override;
    /// <summary>
    /// Informuje VCL, że nie ma potrzeby wymazywania poprzedniego obrazu przed przesunięciem,
    /// ponieważ przesuwane jest rzeczywiste okno systemowe.
    /// </summary>
    /// <returns>Zawsze zwraca <c>False</c>.</returns>
    Function  GetEraseWhenMoving : Boolean; Override;
   Public
    /// <summary>
    /// Niszczy okno podglądu dokowania (jeśli zostało utworzone) i zwalnia obiekt.
    /// </summary>
    Destructor Destroy; Override;
    /// <summary>
    /// Uchwyt Win32 okna podglądu dokowania lub <c>0</c>, jeśli okno nie zostało jeszcze utworzone.
    /// </summary>
    /// <value>Uchwyt <c>HWND</c> okna podglądu.</value>
    Property PreviewHandle : HWND Read fPreview;
  End;

Implementation

 Uses
  System.SysUtils, System.Math;

 Function TWindowDragDockObject.GetEraseWhenMoving : Boolean;
  Begin
   Result := False; // Moving a real window invalidates its old screen area.
  End;

 Procedure TWindowDragDockObject.DrawDragDockImage;
  Var
   r      : TRect;
   w      : Integer;
   h      : Integer;
   Border : Integer;
   Outer  : HRGN;
   Inner  : HRGN;
  Begin
   r := DockRect;
   w := r.Right - r.Left;
   h := r.Bottom - r.Top;
   If (w <= 0) Or (h <= 0) Then
    Begin
     EraseDragDockImage;
     Exit;
    End;
   If fPreview = 0 Then
    Begin
     fPreview := CreateWindowEx(WS_EX_LAYERED Or WS_EX_TRANSPARENT Or WS_EX_TOOLWINDOW Or WS_EX_NOACTIVATE, 'STATIC', Nil, WS_POPUP Or SS_BLACKRECT, 0, 0, 0, 0, 0, 0, HInstance, Nil);
     If fPreview = 0 Then
      RaiseLastOSError;
     SetLayeredWindowAttributes(fPreview, 0, 180, LWA_ALPHA);
    End;
   Border := Min(4, Min(w, h));
   Outer  := CreateRectRgn(0, 0, w, h);
   Try
    Inner := CreateRectRgn(Border, Border, Max(Border, w - Border), Max(Border, h - Border));
    Try
     CombineRgn(Outer, Outer, Inner, RGN_DIFF);
    Finally
     DeleteObject(Inner);
    End;
    If SetWindowRgn(fPreview, Outer, True) <> 0 Then
     Outer := 0; // Window owns the region on success.
   Finally
    If Outer <> 0 Then
     DeleteObject(Outer);
   End;
   SetWindowPos(fPreview, HWND_TOPMOST, r.Left, r.Top, w, h, SWP_NOACTIVATE Or SWP_SHOWWINDOW);
  End;

 Procedure TWindowDragDockObject.EraseDragDockImage;
  Begin
   If fPreview <> 0 Then
    ShowWindow(fPreview, SW_HIDE);
  End;

 Destructor TWindowDragDockObject.Destroy;
  Begin
   If fPreview <> 0 Then
    Begin
     DestroyWindow(fPreview);
     fPreview := 0;
    End;
   Inherited;
  End;

End.
