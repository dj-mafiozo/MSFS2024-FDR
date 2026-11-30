{$StackFrames On}
/// <summary>
/// Jednostka pływającego okna kontenerowego dla odłączanych ramek widoków (np. mapy, wykresów, przyrządów, FMC).
/// </summary>
Unit frmViewWindowU;

Interface

 Uses
  Winapi.Windows, Winapi.Messages, System.Types, System.Classes, Vcl.ActnList, Vcl.Controls, Vcl.Forms, LocalizationU, i18nLocalizer, ViewStateU,
  i18nCore;

 Type
  /// <summary>
  /// Pływające okno hostujące odłączoną ramkę <c>TFrame</c> z obsługą dokowania innych okien,
  /// proporcjonalnego skalowania stref dokowania przy zmianie rozmiaru oraz zwrotu ramki przy zamknięciu.
  /// </summary>
  /// <remarks>
  /// Współpracuje z <see cref="ViewStateU.TViewStateStore"/> w celu utrwalania geometrii okna oraz
  /// automatycznie przywraca hostowaną ramkę do jej macierzystego kontenera przy zamknięciu lub zniszczeniu.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmViewWindow = Class(TLocalizedForm)
    AppTranslator : TTranslator;
    /// <summary>
    /// Weryfikuje, czy przeciągany formularz może zostać zadokowany wewnątrz tego okna (wykluczając siebie i przodków).
    /// </summary>
    /// <param name="Sender">Docelowy kontener dokowania.</param>
    /// <param name="Source">Obiekt przeciągania dokowanego formularza.</param>
    /// <param name="x">Współrzędna pozioma kursora.</param>
    /// <param name="y">Współrzędna pionowa kursora.</param>
    /// <param name="State">Etap operacji przeciągania.</param>
    /// <param name="Accept">Zwraca <c>True</c>, jeśli dokowanie jest dozwolone.</param>
    Procedure ViewDockOver(Sender : TObject; Source : TDragDockObject; x, y : Integer; State : TDragState; Var Accept : Boolean);
    /// <summary>
    /// Blokuje oddokowanie głównej ramki <c>fView</c>, zezwalając na oddokowanie pozostałych zadokowanych okien.
    /// </summary>
    /// <param name="Sender">Kontener dokowania.</param>
    /// <param name="Client">Kontrolka opuszczająca kontener.</param>
    /// <param name="NewTarget">Nowy kontener docelowy lub <c>nil</c>.</param>
    /// <param name="Allow">Zwraca <c>True</c>, jeśli oddokowanie kontrolki jest dozwolone.</param>
    Procedure ViewUnDock(Sender : TObject; Client : TControl; NewTarget : TWinControl; Var Allow : Boolean);
    /// <summary>
    /// Aktualizuje ikonę powiązanej akcji okna po zakończeniu operacji dokowania.
    /// </summary>
    /// <param name="Sender">Formularz kończący dokowanie.</param>
    /// <param name="Target">Obiekt docelowy dokowania lub <c>nil</c>.</param>
    /// <param name="x">Współrzędna pozioma zakończenia dokowania.</param>
    /// <param name="y">Współrzędna pionowa zakończenia dokowania.</param>
    Procedure DockFinished(Sender : TObject; Target : TObject; x, y : Integer);
    /// <summary>
    /// Tworzy obiekt przeciągania <c>TWindowDragDockObject</c> wyświetlający podgląd dokowania okna.
    /// </summary>
    /// <param name="Sender">Formularz rozpoczynający przeciąganie.</param>
    /// <param name="DragObject">Zwracany obiekt podglądu dokowania.</param>
    /// <seealso cref="DockPreviewU.TWindowDragDockObject"/>
    Procedure StartDockPreview(Sender : TObject; Var DragObject : TDragDockObject);
    /// <summary>
    /// Zwraca hostowaną ramkę do jej macierzystego kontenera i zwalnia okno (<c>caFree</c>).
    /// </summary>
    /// <param name="Sender">Zamykany formularz.</param>
    /// <param name="Action">Ustawiane na <c>caFree</c>.</param>
    Procedure FormClose(Sender : TObject; Var Action : TCloseAction);
    /// <summary>
    /// Aktualizuje przetłumaczony tytuł okna po zmianie języka interfejsu.
    /// </summary>
    /// <param name="Sender">Komponent wywołujący zdarzenie tłumaczenia.</param>
    Procedure TranslateTitle(Sender : TObject);
   Private
    fDockResizeSnapshot : TMemoryStream;
    fSnapshotWidth      : Integer;
    fSnapshotHeight     : Integer;
    fApplyingDockResize : Boolean;
    fView               : TFrame;
    fWindowAction       : TAction;
    fDock               : TWinControl;
    fReturned           : TNotifyEvent;
    fTitle              : String;
    fStateStore         : TViewStateStore;
    fViewID             : String;
    Procedure WMWindowPosChanging(Var Msg : TWMWindowPosChanging); Message WM_WINDOWPOSCHANGING;
    Procedure WMSize             (Var Msg : TWMSize); Message WM_SIZE;
    Procedure ReturnView;
   Public
    /// <summary>
    /// Zmienia położenie i rozmiar okna, wykonując wcześniej migawkę drzewa dokowania dla proporcjonalnego przeskalowania stref.
    /// </summary>
    /// <param name="ALeft">Nowa współrzędna lewej krawędzi w pikselach.</param>
    /// <param name="ATop">Nowa współrzędna górnej krawędzi w pikselach.</param>
    /// <param name="AWidth">Nowa szerokość okna w pikselach.</param>
    /// <param name="AHeight">Nowa wysokość okna w pikselach.</param>
    Procedure  SetBounds(ALeft, ATop, AWidth, AHeight : Integer); Override;
    /// <summary>
    /// Zapewnia zwrot hostowanej ramki do macierzystego kontenera i zwalnia bufor migawki dokowania.
    /// </summary>
    Destructor Destroy; Override;
    /// <summary>
    /// Przejmuje ramkę <paramref name="View"/> z kontenera <paramref name="Dock"/>, ustawia tytuł, pomoc kontekstową,
    /// opcjonalnie odtwarza zapisany stan okna i wyświetla formularz.
    /// </summary>
    /// <param name="View">Odłączana ramka widoku.</param>
    /// <param name="Dock">Macierzysty kontener, który zostanie ukryty na czas odłączenia i przywrócony przy zwrocie.</param>
    /// <param name="Title">Klucz tłumaczenia tytułu okna.</param>
    /// <param name="Returned">Zdarzenie wywoływane po zwróceniu ramki do kontenera macierzystego.</param>
    /// <param name="StateStore">Opcjonalny magazyn stanu okien (<see cref="ViewStateU.TViewStateStore"/>); domyślnie <c>nil</c>.</param>
    /// <param name="ViewID">Identyfikator widoku w magazynie <paramref name="StateStore"/>; domyślnie pusty napis.</param>
    Procedure  Attach(View : TFrame; Dock : TWinControl; Const Title : String; Returned : TNotifyEvent; StateStore : TViewStateStore = Nil; Const ViewID : String = '');
  End;

Implementation

 Uses
  DockPreviewU;

 Type
  TDockTreeAccess = Class(TDockTree)
   Property RelativeSizes;
  End;

// This is an in-memory snapshot emitted by this exact VCL DockManager, not a file format.
// Scaling absolute zone limits avoids VCL's monitor-relative serialization and its leaf-axis ambiguity.

 Function ScaleDockSnapshot(Stream : TMemoryStream; OldW, OldH, NewW, NewH : Integer) : Boolean;
  Var
   Version    : Integer;
   Count      : Integer;
   i          : Integer;
   l          : Integer;
   NameSize   : Integer;
   Value      : Integer;
   Relative   : Byte;
   RootOrient : Byte;
   Orient     : Byte;
   Parents    : Array [0..255] Of Byte;
   PosValue   : Int64;

   Procedure SkipName;
    Begin
     Stream.ReadBuffer(NameSize, SizeOf(NameSize));
     Stream.Position := Stream.Position + NameSize;
    End;

   Procedure ScaleValue(Vertical : Boolean);
    Begin
     PosValue := Stream.Position;
     Stream.ReadBuffer(Value, SizeOf(Value));
     If Vertical Then
      Value := MulDiv(Value, NewH, OldH)
     Else
      Value          := MulDiv(Value, NewW, OldW);
     Stream.Position := PosValue;
     Stream.WriteBuffer(Value, SizeOf(Value));
    End;

  Begin
   Result := False;
   If (OldW <= 0) Or (OldH <= 0) Or (NewW <= 0) Or (NewH <= 0) Then
    Exit;
   Stream.Position := 0;
   Stream.ReadBuffer(Version, SizeOf(Version));
   If Version <> $00080000 Then
    Exit;
   Stream.ReadBuffer(Relative, 1);
   If Relative <> 0 Then
    Exit;
   Stream.ReadBuffer(RootOrient, 1);
   Stream.ReadBuffer(Count, SizeOf(Count));
   For i := 1 To Count Do
    SkipName;
   ScaleValue(Integer(RootOrient) = Integer(doHorizontal));
   While Stream.Position < Stream.Size Do
    Begin
     Stream.ReadBuffer(l, SizeOf(l));
     If l = -1 Then
      Begin
       Result := True;
       Break;
      End;
     If (l < 0) Or (l > 255) Then
      Exit;
     Stream.ReadBuffer(Orient, 1);
     Parents[l] := Orient;
     If l = 0 Then
      ScaleValue(Integer(RootOrient) <> Integer(doHorizontal))
     Else
      ScaleValue(Integer(Parents[l - 1]) = Integer(doHorizontal));
     SkipName;
    End;
   Stream.Position := 0;
  End;
{$R *.dfm}

 Procedure TfrmViewWindow.SetBounds(ALeft, ATop, AWidth, AHeight : Integer);
  Begin
   If Not fApplyingDockResize And ((AWidth <> Width) Or (AHeight <> Height)) And (DockClientCount > 1) And (DockManager <> Nil) And ((fDockResizeSnapshot = Nil) Or (fDockResizeSnapshot.Size = 0)) Then
    Begin
     If fDockResizeSnapshot = Nil Then
      fDockResizeSnapshot := TMemoryStream.Create;
     fDockResizeSnapshot.Clear;
     TDockTreeAccess(DockManager As TDockTree).RelativeSizes := False;
     fSnapshotWidth                                          := ClientWidth;
     fSnapshotHeight                                         := ClientHeight;
     DockManager.SaveToStream(fDockResizeSnapshot);
    End;
   Inherited;
  End;

 Procedure TfrmViewWindow.WMWindowPosChanging(Var Msg : TWMWindowPosChanging);
  Begin
   If Not fApplyingDockResize And ((Msg.WindowPos.flags And SWP_NOSIZE) = 0) And (DockClientCount > 1) And (DockManager <> Nil) And ((fDockResizeSnapshot = Nil) Or (fDockResizeSnapshot.Size = 0)) Then
    Begin
     If fDockResizeSnapshot = Nil Then
      fDockResizeSnapshot := TMemoryStream.Create;
     fDockResizeSnapshot.Clear;
     TDockTreeAccess(DockManager As TDockTree).RelativeSizes := False;
     fSnapshotWidth                                          := ClientWidth;
     fSnapshotHeight                                         := ClientHeight;
     DockManager.SaveToStream(fDockResizeSnapshot);
    End;
   Inherited;
  End;

 Procedure TfrmViewWindow.WMSize(Var Msg : TWMSize);
  Begin
   Inherited;
   If Not fApplyingDockResize And (fDockResizeSnapshot <> Nil) And (fDockResizeSnapshot.Size > 0) And (Msg.SizeType <> SIZE_MINIMIZED) Then
    Begin
     fApplyingDockResize := True;
     Try
      fDockResizeSnapshot.Position := 0;
      If ScaleDockSnapshot(fDockResizeSnapshot, fSnapshotWidth, fSnapshotHeight, ClientWidth, ClientHeight) Then
       DockManager.LoadFromStream(fDockResizeSnapshot);
     Finally
      fDockResizeSnapshot.Clear;
      fApplyingDockResize := False;
     End;
    End;
  End;

 Procedure TfrmViewWindow.ViewDockOver(Sender : TObject; Source : TDragDockObject; x, y : Integer; State : TDragState; Var Accept : Boolean);
  Var
   p : TWinControl;
  Begin
   Accept := (Source.Control Is TCustomForm) And (Source.Control <> Self);
   p      := Self;
   While (p <> Nil) And Accept Do
    Begin
     If p = Source.Control Then
      Accept := False;
     p       := p.Parent;
    End;
  End;

 Procedure TfrmViewWindow.ViewUnDock(Sender : TObject; Client : TControl; NewTarget : TWinControl; Var Allow : Boolean);
  Begin
   Allow := (Client <> fView) Or (fApplyingDockResize And (NewTarget = Self));
  End;

 Procedure TfrmViewWindow.StartDockPreview(Sender : TObject; Var DragObject : TDragDockObject);
  Begin
   DragObject := TWindowDragDockObject.Create(Self);
  End;

 Procedure TfrmViewWindow.Attach(View : TFrame; Dock : TWinControl; Const Title : String; Returned : TNotifyEvent; StateStore : TViewStateStore; Const ViewID : String);
  Begin
   fViewID := ViewID;
   fView   := View;
   If View.FindComponent('aWindow') Is TAction Then
    fWindowAction := TAction(View.FindComponent('aWindow'))
   Else If View.FindComponent('aMapWindow') Is TAction Then
    fWindowAction := TAction(View.FindComponent('aMapWindow'))
   Else If View.FindComponent('aGraphWindow') Is TAction Then
    fWindowAction := TAction(View.FindComponent('aGraphWindow'));
   If fWindowAction <> Nil Then
    fWindowAction.ImageIndex := 1;
   HelpType                  := htContext;
   HelpContext               := View.HelpContext;
   fDock                     := Dock;
   fReturned                 := Returned;
   fTitle                    := Title;
   TranslateTitle(Self);
   View.Parent := Self;
   View.Align  := alClient;
   View.Align  := alNone;
   View.ManualDock(Self, Nil, alClient);
   Dock.Visible := False;
   If StateStore <> Nil Then
    Begin
     StateStore.Opened(fViewID, Self);
     fStateStore := StateStore;
    End;
   Show;
  End;

 Procedure TfrmViewWindow.DockFinished(Sender : TObject; Target : TObject; x, y : Integer);
  Begin
   If fWindowAction <> Nil Then
    If HostDockSite = Nil Then
     fWindowAction.ImageIndex := 1
    Else
     fWindowAction.ImageIndex := 0;
  End;

 Procedure TfrmViewWindow.TranslateTitle(Sender : TObject);
  Begin
   If fTitle <> '' Then
    Caption := Tr(fTitle);
  End;

 Procedure TfrmViewWindow.ReturnView;
  Var
   View     : TFrame;
   Dock     : TWinControl;
   Returned : TNotifyEvent;
   Store    : TViewStateStore;
   i        : Integer;
   Client   : TControl;
   p        : TPoint;
   r        : TRect;
  Begin
   fApplyingDockResize := True;
   If fDockResizeSnapshot <> Nil Then
    fDockResizeSnapshot.Clear;
   // Other views remain alive when their floating dock host is closed.
   For i := DockClientCount - 1 Downto 0 Do
    Begin
     Client := DockClients[i];
     If Client <> fView Then
      Begin
       p := Client.ClientToScreen(Point(0, 0));
       r := Rect(p.x, p.y, p.x + Client.Width, p.y + Client.Height);
       Client.ManualFloat(r);
      End;
    End;
   If fWindowAction <> Nil Then
    fWindowAction.ImageIndex := 0;
   fWindowAction             := Nil;
   View                      := fView;
   Dock                      := fDock;
   Returned                  := fReturned;
   fView                     := Nil;
   fDock                     := Nil;
   fReturned                 := Nil;
   Store                     := fStateStore;
   fStateStore               := Nil;
   Try
    If Store <> Nil Then
     Store.Returned(fViewID);
   Finally
    If (View <> Nil) And (Dock <> Nil) Then
     Begin
      View.Dock(Nil, View.BoundsRect);
      View.Parent  := Dock;
      View.Align   := alClient;
      Dock.Visible := True;
     End;
    If Assigned(Returned) Then
     Returned(Self);
   End;
  End;

 Procedure TfrmViewWindow.FormClose(Sender : TObject; Var Action : TCloseAction);
  Begin
   ReturnView;
   Action := caFree;
  End;

 Destructor TfrmViewWindow.Destroy;
  Begin
   ReturnView;
   fDockResizeSnapshot.Free;
   Inherited;
  End;

End.
