/// <summary>
/// Zapewnia pomocnicze procedury supersamplingu GDI, skalowania bitmap z wygładzaniem <c>HALFTONE</c>
/// oraz przekształcania regionów przycinania dla wyświetlaczy przyrządów pokładowych.
/// </summary>
Unit InstrumentRenderU;

Interface

 Uses
  Winapi.Windows, System.Types, Vcl.Graphics;

/// <summary>
/// Przygotowuje bufor bitmapowy do renderowania z supersamplingiem i mapowaniem <c>MM_ANISOTROPIC</c>
/// w logicznym układzie współrzędnych <paramref name="LogicalWidth"/> x <paramref name="LogicalHeight"/>.
/// </summary>
/// <param name="Bitmap">Docelowy bufor bitmapowy (zostanie przeskalowany i zablokowany).</param>
/// <param name="LogicalWidth">Szerokość logicznego układu współrzędnych.</param>
/// <param name="LogicalHeight">Wysokość logicznego układu współrzędnych.</param>
/// <param name="TargetWidth">Docelowa szerokość na ekranie w pikselach.</param>
/// <param name="TargetHeight">Docelowa wysokość na ekranie w pikselach.</param>
/// <returns>Identyfikator zapisanego stanu DC (<c>SaveDC</c>), który należy przekazać do <see cref="EndInstrumentRender"/>.</returns>
/// <remarks>
/// Każde wywołanie musi zostać sparowane z <see cref="EndInstrumentRender"/> w bloku <c>try..finally</c>.
/// </remarks>

 Function BeginInstrumentRender(Bitmap : TBitmap; LogicalWidth, LogicalHeight, TargetWidth, TargetHeight : Integer) : Integer;
 /// <summary>
 /// Przywraca stan DC bufora i odblokowuje płótno bitmapy po zakończeniu renderowania.
 /// </summary>
 /// <param name="Bitmap">Bufor bitmapowy przekazany wcześniej do <see cref="BeginInstrumentRender"/>.</param>
 /// <param name="SavedDC">Identyfikator zapisanego stanu DC zwrócony przez <see cref="BeginInstrumentRender"/>.</param>
 Procedure EndInstrumentRender(Bitmap : TBitmap; SavedDC : Integer);
 /// <summary>
 /// Kopiuje wyrenderowaną bitmapę przyrządu na docelowe płótno ze skalowaniem <c>HALFTONE</c>.
 /// </summary>
 /// <param name="Canvas">Docelowe płótno ekranowe lub bufora.</param>
 /// <param name="Target">Docelowy prostokąt rysowania.</param>
 /// <param name="Bitmap">Źródłowa bitmapa z wyrenderowanym przyrządem.</param>
 Procedure DrawInstrumentBitmap(Canvas : TCanvas; Const Target : TRect; Bitmap : TBitmap);
 /// <summary>
 /// Ustawia region przycinania na płótnie z automatycznym przeliczeniem współrzędnych logicznych na piksele urządzenia.
 /// </summary>
 /// <param name="Canvas">Docelowe płótno z aktywnym mapowaniem logicznym.</param>
 /// <param name="Region">Uchwyt regionu <c>HRGN</c> określonego we współrzędnych logicznych.</param>
 /// <param name="Mode">Tryb łączenia regionu przekazywany do <c>ExtSelectClipRgn</c> (domyślnie <c>RGN_COPY</c>).</param>
 /// <exception cref="System.SysUtils.EOSError">Zgłaszany, gdy <c>ExtCreateRegion</c> nie zdoła utworzyć przeskalowanego regionu.</exception>
 Procedure SelectInstrumentClip(Canvas : TCanvas; Region : HRGN; Mode : Integer = RGN_COPY);

Implementation

 Uses
  System.Math, System.SysUtils;

 Function BeginInstrumentRender(Bitmap : TBitmap; LogicalWidth, LogicalHeight, TargetWidth, TargetHeight : Integer) : Integer;
  Var
   Factor : Integer;
   Scale  : Double;
  Begin
   LogicalWidth  := Max(1, LogicalWidth);
   LogicalHeight := Max(1, LogicalHeight);
   Scale         := Min(TargetWidth / LogicalWidth, TargetHeight / LogicalHeight);
   Factor        := EnsureRange(Ceil(Max(0.01, Scale) * 2), 1, 8);
   // Limit supersampling memory for large or multi-engine surfaces.
   While (Factor > 1) And (Int64(LogicalWidth) * LogicalHeight * Factor * Factor > 8 * 1024 * 1024) Do
    Dec(Factor);
   Bitmap.PixelFormat := pf32bit;
   Bitmap.SetSize(LogicalWidth * Factor, LogicalHeight * Factor);
   Bitmap.Canvas.Font.Quality := fqAntialiased;
   Bitmap.Canvas.Lock;
   Result := SaveDC(Bitmap.Canvas.Handle);
   SetMapMode(Bitmap.Canvas.Handle, MM_ANISOTROPIC);
   SetWindowExtEx(Bitmap.Canvas.Handle, LogicalWidth, LogicalHeight, Nil);
   SetViewportExtEx(Bitmap.Canvas.Handle, Bitmap.Width, Bitmap.Height, Nil);
   SetWindowOrgEx(Bitmap.Canvas.Handle, 0, 0, Nil);
   SetViewportOrgEx(Bitmap.Canvas.Handle, 0, 0, Nil);
  End;

 Procedure EndInstrumentRender(Bitmap : TBitmap; SavedDC : Integer);
  Begin
   Try
    RestoreDC(Bitmap.Canvas.Handle, SavedDC);
    Bitmap.Canvas.Refresh;
   Finally
    Bitmap.Canvas.Unlock;
   End;
  End;

 Procedure DrawInstrumentBitmap(Canvas : TCanvas; Const Target : TRect; Bitmap : TBitmap);
  Var
   DC : Integer;
  Begin
   If (Target.Width <= 0) Or (Target.Height <= 0) Then
    Exit;
   Canvas.Lock;
   Bitmap.Canvas.Lock;
   DC := SaveDC(Canvas.Handle);
   Try
    SetStretchBltMode(Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Canvas.Handle, 0, 0, Nil);
    StretchBlt(Canvas.Handle, Target.Left, Target.Top, Target.Width, Target.Height, Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height, SRCCOPY);
   Finally
    RestoreDC(Canvas.Handle, DC);
    Bitmap.Canvas.Unlock;
    Canvas.Unlock;
   End;
  End;

 Procedure SelectInstrumentClip(Canvas : TCanvas; Region : HRGN; Mode : Integer);
  Var
   Size      : DWORD;
   Data      : TBytes;
   Transform : TXForm;
   p         : Array [0..1] Of TPoint;
   Scaled    : HRGN;
  Begin
   Size := GetRegionData(Region, 0, Nil);
   If Size = 0 Then
    Exit;
   SetLength(Data, Size);
   GetRegionData(Region, Size, PRgnData(@Data[0]));
   p[0] := Point(0, 0);
   p[1] := Point(1, 1);
   LPtoDP(Canvas.Handle, p[0], 2);
   FillChar(Transform, SizeOf(Transform), 0);
   Transform.eM11 := p[1].X - p[0].X;
   Transform.eM22 := p[1].Y - p[0].Y;
   Transform.eDx  := p[0].X;
   Transform.eDy  := p[0].Y;
   Scaled         := ExtCreateRegion(@Transform, Size, PRgnData(@Data[0])^);
   If Scaled = 0 Then
    RaiseLastOSError;
   Try
    ExtSelectClipRgn(Canvas.Handle, Scaled, Mode);
   Finally
    DeleteObject(Scaled);
   End;
  End;

End.
