{$StackFrames On}
/// <summary>
/// Implementuje interaktywną kontrolkę mapy trasy lotu opartej na kafelkach OpenStreetMap
/// z asynchronicznym pobieraniem kafelków w tle i lokalną pamięcią podręczną na dysku.
/// </summary>
Unit FlightMapU;

Interface

 Uses
  AppPathsU, Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Math, System.UITypes, System.IOUtils,
  System.SyncObjs, System.Generics.Collections, System.Net.HttpClient, Vcl.Controls,
  Vcl.Graphics, Vcl.ExtCtrls, Vcl.Imaging.pngimage,
  FlightDatabaseU, FlightPlanU, LocalizationU;

 Type
  /// <summary>
  /// Wątek roboczy pobierający brakujące lub wygasłe (starsze niż 7 dni) kafelki mapy PNG
  /// z serwera OpenStreetMap do lokalnego katalogu pamięci podręcznej.
  /// </summary>
  /// <threadsafety static="true" instance="true"/>
  TTileWorker = Class(TThread)
   Private
    fQueue : TThreadList<String>;
    fRoot  : String;
   Protected
    /// <summary>Główna pętla wątku pobierająca kolejne klucze kafelków z kolejki.</summary>
    Procedure Execute; Override;
   Public
    /// <summary>
    /// Tworzy wątek pobierania kafelków (w stanie wstrzymanym) ze wskazanym katalogiem cache.
    /// </summary>
    /// <param name="Root">Ścieżka bazowego katalogu zapisu kafelków PNG.</param>
    Constructor Create(Const Root : String);
    /// <summary>
    /// Kończy pracę wątku, oczekuje na jego zatrzymanie i zwalnia kolejkę żądań.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Dodaje klucz kafelka (w formacie <c>z/x/y</c>) do kolejki pobierania.
    /// </summary>
    /// <param name="Key">Klucz kafelka w konwencji Slippy Map (<c>zoom/x/y</c>).</param>
    Procedure   Request(Const Key : String);
  End;

/// <summary>
/// Kontrolka VCL wyświetlająca trasę lotu, plan lotu oraz bieżącą pozycję samolotu
/// na podkładzie mapowym Web Mercator z obsługą przesuwania i przybliżania myszą.
/// </summary>
/// <permission cref="Vcl.Controls.TCustomControl">Operacje rysowania i obsługi zdarzeń wymagają wątku głównego VCL.</permission>

  TFlightMap = Class(TCustomControl)
   Private
    fWorker    : TTileWorker;
    fCache     : TObjectDictionary<String, TPngImage>;
    fRequested : TDictionary<String, Boolean>;
    fTimer     : TTimer;
    fRoot      : String;
    fZoom      : Integer;
    fX         : Double;
    fY         : Double;
    fDrag      : Boolean;
    fLast      : TPoint;
    fData      : TTripPlot;
    fCursor    : Integer;
    Procedure Tick   (Sender : TObject);
    Function  Project(Lat, Lon : Double) : TPointF;
   Protected
    /// <summary>Renderuje kafelki mapy, plan lotu, ślad trasy oraz znacznik bieżącej pozycji.</summary>
    Procedure Paint; Override;
    /// <summary>Rozpoczyna przeciąganie mapy lewym przyciskiem myszy.</summary>
    Procedure MouseDown(Button : TMouseButton; Shift : TShiftState; x, y : Integer); Override;
    /// <summary>Kończy przeciąganie mapy.</summary>
    Procedure MouseUp(Button : TMouseButton; Shift : TShiftState; x, y : Integer); Override;
    /// <summary>Przesuwa środek mapy podczas przeciągania myszą.</summary>
    Procedure MouseMove(Shift : TShiftState; x, y : Integer); Override;
    /// <summary>Zmienia poziom przybliżenia mapy kółkiem myszy.</summary>
    Function  DoMouseWheel(Shift : TShiftState; WheelDelta : Integer; MousePos : TPoint) : Boolean; Override;
   Public
    /// <summary>Określa, czy mapa ma pobierać i wyświetlać kafelki podkładowe OpenStreetMap.</summary>
    TilesEnabled : Boolean;
    /// <summary>
    /// Tworzy kontrolkę mapy, uruchamia wątek <see cref="TTileWorker"/> oraz timer odświeżania kafelków.
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu VCL.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Zatrzymuje wątek pobierania kafelków i zwalnia pamięć podręczną obrazów.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Ustawia wykres lotu do wyświetlenia na mapie, zeruje kursor i dopasowuje widok do trasy.
    /// </summary>
    /// <param name="Data">Obiekt <see cref="TTripPlot"/> do wyświetlenia (lub <c>nil</c>).</param>
    Procedure   SetData(Data : TTripPlot);
    /// <summary>
    /// Ustawia indeks bieżącego punktu lotu (znacznika samolotu) i odświeża mapę.
    /// </summary>
    /// <param name="Index">Indeks punktu w <c>TTripPlot.Points</c>.</param>
    Procedure   SetCursor(Index : Integer);
    /// <summary>
    /// Dopasowuje środek i poziom przybliżenia mapy tak, aby objąć całą trasę lotu.
    /// </summary>
    Procedure   Fit;
  End;

Implementation

 Constructor TTileWorker.Create(Const Root : String);
  Begin
   Inherited Create(True);
   FreeOnTerminate := False;
   fRoot           := Root;
   fQueue          := TThreadList<String>.Create;
  End;

 Destructor TTileWorker.Destroy;
  Begin
   Terminate;
   WaitFor;
   fQueue.Free;
   Inherited;
  End;

 Procedure TTileWorker.Request(Const Key : String);
  Begin
   fQueue.Add(Key);
  End;

 Procedure TTileWorker.Execute;
  Var
   HTTP     : THTTPClient;
   List     : TList<String>;
   Key      : String;
   Path     : String;
   Tmp      : String;
   Response : IHTTPResponse;
   Stream   : TMemoryStream;
  Begin
   HTTP := THTTPClient.Create;
   Try
    HTTP.UserAgent         := 'MSFS-FDR-Delphi/1.0';
    HTTP.ConnectionTimeout := 2000;
    HTTP.ResponseTimeout   := 3000;
    While Not Terminated Do
     Begin
      Key  := '';
      List := fQueue.LockList;
      Try
       If List.Count > 0 Then
        Begin
         Key := List[0];
         List.Delete(0);
        End;
      Finally
       fQueue.UnlockList;
      End;
      If Key = '' Then
       Begin
        Sleep(100);
        Continue;
       End;
      Path := TPath.Combine(fRoot, Key.Replace('/', '_') + '.png');
      If FileExists(Path) And (Now - TFile.GetLastWriteTime(Path) < 7) Then
       Continue;
      Stream := TMemoryStream.Create;
      Try
       Response := HTTP.Get('https://tile.openstreetmap.org/' + Key + '.png', Stream);
       If (Response.StatusCode = 200) And Not Terminated Then
        Begin
         ForceDirectories(fRoot);
         Tmp := Path + '.tmp';
         Stream.SaveToFile(Tmp);
         If FileExists(Path) Then
          DeleteFile(Path);
         RenameFile(Tmp, Path);
        End;
      Except
      End;
      Stream.Free;
     End;
   Finally
    HTTP.Free;
   End;
  End;

 Constructor TFlightMap.Create(AOwner : TComponent);
  Begin
   Inherited;
   ParentBiDiMode := False;
   BiDiMode       := bdLeftToRight;
   DoubleBuffered := True;
   fZoom          := 4;
   TilesEnabled   := True;
   fRoot          := TPath.Combine(AppDataDirectory, 'tiles');
   fCache         := TObjectDictionary<String, TPngImage>.Create([doOwnsValues]);
   fRequested     := TDictionary<String, Boolean>.Create;
   fWorker        := TTileWorker.Create(fRoot);
   fWorker.Start;
   fTimer          := TTimer.Create(Self);
   fTimer.Interval := 500;
   fTimer.OnTimer  := Tick;
   fX              := Project(52, 19).x;
   fY              := Project(52, 19).y;
  End;

 Destructor TFlightMap.Destroy;
  Begin
   If Assigned(fTimer) Then
    fTimer.Enabled := False;
   fWorker.Free;
   fCache.Free;
   fRequested.Free;
   Inherited;
  End;

 Procedure TFlightMap.Tick(Sender : TObject);
  Begin
   Invalidate;
  End;

 Function TFlightMap.Project(Lat, Lon : Double) : TPointF;
  Var
   Size : Double;
  Begin
   Size     := 256 * Power(2, fZoom);
   Lat      := EnsureRange(Lat, -85.051128, 85.051128);
   Result.x := (Lon + 180) / 360 * Size;
   Result.y := (1 - Ln(Tan(DegToRad(Lat)) + 1 / Cos(DegToRad(Lat))) / Pi) / 2 * Size;
  End;

 Procedure TFlightMap.Paint;
  Const
   Colors : Array [0..7] Of Integer = ($55BB11, $3344DD, $CC6600, $AA44AA, $00AAAA, $EE6699, $CCAAAA, $8855EE);
  Var
   x            : Integer;
   y            : Integer;
   TX           : Integer;
   TY           : Integer;
   n            : Integer;
   Key          : String;
   Path         : String;
   PNG          : TPngImage;
   p            : TPointF;
   i            : Integer;
   ContactPoint : TContactView;
   PlanPoint    : TPlanPoint;

   Procedure HoldingSymbol(Const Fix : TPlanPoint; CX, CY : Integer);
    Var
     Step  : Integer;
     Angle : Double;
     h     : Double;
     n     : Double;
     e     : Double;
     PX    : Integer;
     PY    : Integer;
    Begin
     // A fixed-size cartographic holding symbol, not a predicted flown trajectory.
     If IsNan(Fix.Course) Or IsInfinite(Fix.Course) Then
      Exit;
     h                := DegToRad(Fix.Course);
     Canvas.Pen.Width := 1;
     For Step         := 0 To 48 Do
      Begin
       Angle := Step * 2 * Pi / 48;
       n     := 22 + 22 * Cos(Angle);
       e     := 9 * Sin(Angle);
       If Fix.TurnDirection = 1 Then
        e := -e;
       PX := CX + Round(n * Sin(h) + e * Cos(h));
       PY := CY - Round(n * Cos(h) - e * Sin(h));
       If Step = 0 Then
        Canvas.MoveTo(PX, PY)
       Else
        Canvas.LineTo(PX, PY);
      End;
    End;

  Begin
   Canvas.Brush.Color := $30251B;
   Canvas.FillRect(ClientRect);
   n := Round(Power(2, fZoom));
   If TilesEnabled Then
    For y  := Floor((fY - Height / 2) / 256) To Floor((fY + Height / 2) / 256) Do
     For x := Floor((fX - Width / 2) / 256) To Floor((fX + Width / 2) / 256) Do
      Begin
       If (y < 0) Or (y >= n) Then
        Continue;
       TX  := ((x Mod n) + n) Mod n;
       TY  := y;
       Key := IntToStr(fZoom) + '/' + IntToStr(TX) + '/' + IntToStr(TY);
       If Not fCache.TryGetValue(Key, PNG) Then
        Begin
         Path := TPath.Combine(fRoot, Key.Replace('/', '_') + '.png');
         If FileExists(Path) Then
          Begin
           PNG := TPngImage.Create;
           Try
            PNG.LoadFromFile(Path);
            fCache.Add(Key, PNG);
           Except
            PNG.Free;
            PNG := Nil;
           End;
          End;
         If Not fRequested.ContainsKey(Key) Then
          Begin
           fRequested.Add(Key, True);
           fWorker.Request(Key);
          End;
        End;
       If Assigned(PNG) Then
        Canvas.Draw(Round(x * 256 - fX + Width / 2), Round(y * 256 - fY + Height / 2), PNG);
      End;
   If Assigned(fData) Then
    Begin
     If fData.FlightPlan <> Nil Then
      Begin
       Canvas.Pen.Color := clFuchsia;
       Canvas.Pen.Width := 1;
       Canvas.Pen.Style := psSolid;
       For i            := 0 To fData.FlightPlan.Points.Count - 1 Do
        Begin
         PlanPoint := fData.FlightPlan.Points[i];
         If PlanPoint.MissedApproach Then
          Canvas.Pen.Color := clDkGray
         Else
          Canvas.Pen.Color := clFuchsia;
         p                 := Project(PlanPoint.Lat, PlanPoint.Lon);
         x                 := Round(p.x - fX + Width / 2);
         y                 := Round(p.y - fY + Height / 2);
         If (i = 0) Or PlanPoint.BreakBefore Then
          Canvas.MoveTo(x, y)
         Else
          Canvas.LineTo(x, y);

        End;
       Canvas.Pen.Style := psSolid;
      End;
     Canvas.Pen.Color := $55BB11;
     Canvas.Pen.Width := 3;
     For i            := 0 To fData.Points.Count - 1 Do
      Begin
       p                := Project(fData.Points[i].Lat, fData.Points[i].Lon);
       Canvas.Pen.Color := Colors[fData.Points[i].GroupID Mod 8];
       If (i = 0) Or fData.Points[i].BreakBefore Then
        Canvas.MoveTo(Round(p.x - fX + Width / 2), Round(p.y - fY + Height / 2))
       Else
        Canvas.LineTo(Round(p.x - fX + Width / 2), Round(p.y - fY + Height / 2));
      End;
     If fData.FlightPlan <> Nil Then
      For PlanPoint In fData.FlightPlan.Points Do
       Begin
        If PlanPoint.Ident = '' Then
         Continue;
        p                  := Project(PlanPoint.Lat, PlanPoint.Lon);
        x                  := Round(p.x - fX + Width / 2);
        y                  := Round(p.y - fY + Height / 2);
        Canvas.Pen.Width   := 1;
        Canvas.Pen.Style   := psSolid;
        Canvas.Brush.Style := bsClear;
        If PlanPoint.MissedApproach Then
         Canvas.Pen.Color := clDkGray
        Else
         Canvas.Pen.Color := clFuchsia;
        Canvas.Font.Color := Canvas.Pen.Color;
        Canvas.Rectangle(x - 3, y - 3, x + 4, y + 4);
        Canvas.TextOut(x + 5, y + 3, Trim(PlanPoint.Ident + ' ' + PlanPoint.ConstraintText));
        If (PlanPoint.LegType = 'HA') Or (PlanPoint.LegType = 'HF') Or (PlanPoint.LegType = 'HM') Then
         HoldingSymbol(PlanPoint, x, y);
        Canvas.Brush.Style := bsSolid;
       End;
     For ContactPoint In fData.Contacts Do
      Begin
       p                  := Project(ContactPoint.Lat, ContactPoint.Lon);
       x                  := Round(p.x - fX + Width / 2);
       y                  := Round(p.y - fY + Height / 2);
       Canvas.Pen.Color   := clWhite;
       Canvas.Brush.Color := clLime;
       If ContactPoint.Kind = Tr('Landing') Then
        Canvas.Brush.Color := clRed;
       Canvas.Rectangle(x - 5, y - 5, x + 5, y + 5);
      End;
     If (fCursor >= 0) And (fCursor < fData.Points.Count) Then
      Begin
       p                  := Project(fData.DisplayPoint(fCursor).Lat, fData.DisplayPoint(fCursor).Lon);
       x                  := Round(p.x - fX + Width / 2);
       y                  := Round(p.y - fY + Height / 2);
       Canvas.Brush.Color := clYellow;
       Canvas.Pen.Color   := clBlack;
       Canvas.Ellipse(x - 6, y - 6, x + 6, y + 6);
      End;
    End;
   Canvas.Font.Color  := clBlack;
   Canvas.Brush.Color := clWhite;
   Canvas.TextOut(4, Height - 20, Tr(#169' OpenStreetMap contributors | k'#243#322'ko: zoom, przeci'#261'gnij: mapa'));
  End;

 Procedure TFlightMap.SetData(Data : TTripPlot);
  Begin
   fData   := Data;
   fCursor := 0;
   Fit;
  End;

 Procedure TFlightMap.SetCursor(Index : Integer);
  Begin
   fCursor := Index;
   Invalidate;
  End;

 Procedure TFlightMap.Fit;
  Var
   MinX      : Double;
   MaxX      : Double;
   MinY      : Double;
   MaxY      : Double;
   p         : TPointF;
   Item      : TPlotPoint;
   PlanPoint : TPlanPoint;
  Begin
   If Not Assigned(fData) Then
    Exit;
   If fData.Points.Count = 0 Then
    If (fData.FlightPlan = Nil) Or (fData.FlightPlan.Points.Count = 0) Then
     Exit;
   fZoom := 16;
   Repeat
    MinX := MaxDouble;
    MinY := MaxDouble;
    MaxX := -MaxDouble;
    MaxY := -MaxDouble;
    For Item In fData.Points Do
     Begin
      p    := Project(Item.Lat, Item.Lon);
      MinX := Min(MinX, p.x);
      MaxX := Max(MaxX, p.x);
      MinY := Min(MinY, p.y);
      MaxY := Max(MaxY, p.y);
     End;
    If fData.FlightPlan <> Nil Then
     For PlanPoint In fData.FlightPlan.Points Do
      Begin
       p    := Project(PlanPoint.Lat, PlanPoint.Lon);
       MinX := Min(MinX, p.x);
       MaxX := Max(MaxX, p.x);
       MinY := Min(MinY, p.y);
       MaxY := Max(MaxY, p.y);
      End;
    If ((MaxX - MinX < Width - 60) And (MaxY - MinY < Height - 60)) Or (fZoom = 2) Then
     Break;
    Dec(fZoom);
   Until False;
   fX := (MinX + MaxX) / 2;
   fY := (MinY + MaxY) / 2;
   Invalidate;
  End;

 Procedure TFlightMap.MouseDown(Button : TMouseButton; Shift : TShiftState; x, y : Integer);
  Begin
   Inherited;
   If Button = mbLeft Then
    Begin
     fDrag        := True;
     fLast        := Point(x, y);
     MouseCapture := True;
    End;
  End;

 Procedure TFlightMap.MouseUp(Button : TMouseButton; Shift : TShiftState; x, y : Integer);
  Begin
   Inherited;
   fDrag        := False;
   MouseCapture := False;
  End;

 Procedure TFlightMap.MouseMove(Shift : TShiftState; x, y : Integer);
  Begin
   Inherited;
   If fDrag Then
    Begin
     fX    := fX + fLast.x - x;
     fY    := fY + fLast.y - y;
     fLast := Point(x, y);
     Invalidate;
    End;
  End;

 Function TFlightMap.DoMouseWheel(Shift : TShiftState; WheelDelta : Integer; MousePos : TPoint) : Boolean;
  Var
   Old    : Integer;
   Factor : Double;
  Begin
   Old    := fZoom;
   fZoom  := EnsureRange(fZoom + Sign(WheelDelta), 2, 19);
   Factor := Power(2, fZoom - Old);
   fX     := fX * Factor;
   fY     := fY * Factor;
   Invalidate;
   Result := True;
  End;

End.
