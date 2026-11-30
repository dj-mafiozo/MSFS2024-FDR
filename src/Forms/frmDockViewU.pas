/// <summary>
/// Jednostka okna dokowalnego hostującego pojedynczą zakładkę widoku oraz funkcji serializacji drzewa dokowania.
/// </summary>
Unit frmDockViewU;

Interface

 Uses
  System.Classes, System.IniFiles, System.Types, Vcl.Forms, Vcl.Controls, Vcl.ComCtrls;

 Type
  /// <summary>
  /// Formularz pośredniczący umożliwiający dokowanie i oddokowywanie zakładki <c>TTabSheet</c> między panelem zakładek a oknem pływającym.
  /// </summary>
  /// <remarks>
  /// Przechowuje oryginalną stronę <see cref="Page"/> i jej macierzysty <c>TPageControl</c>, obsługuje podgląd
  /// dokowania (<see cref="StartDockPreview"/>), zapamiętuje położenie pływające oraz zapisuje i odtwarza układ
  /// w pliku konfiguracyjnym INI.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmDockView = Class(TForm)
   /// <summary>
   /// Dopasowuje rozmiar formularza i osadzonej zakładki do obszaru klienta oraz aktualizuje ikonę akcji <c>aWindow</c>.
   /// </summary>
   /// <param name="Sender">Obiekt wywołujący zdarzenie zmiany rozmiaru lub układu.</param>
    Procedure FitClient(Sender : TObject);
    /// <summary>
    /// Tworzy niestandardowy obiekt przeciągania z podglądem dokowania okna.
    /// </summary>
    /// <param name="Sender">Formularz rozpoczynający operację dokowania.</param>
    /// <param name="DragObject">Zwracany obiekt <c>TWindowDragDockObject</c> obsługujący podgląd dokowania.</param>
    /// <seealso cref="DockPreviewU.TWindowDragDockObject"/>
    Procedure StartDockPreview(Sender : TObject; Var DragObject : TDragDockObject);
    /// <summary>
    /// Przechwytuje zamknięcie okna pływającego i zamiast je niszczyć, dokuje je z powrotem do macierzystego <c>TPageControl</c>.
    /// </summary>
    /// <param name="Sender">Zamykany formularz.</param>
    /// <param name="Action">Zawsze ustawiane na <c>caNone</c>, aby zachować okno dokowalne.</param>
    Procedure FormClose(Sender : TObject; Var Action : TCloseAction);
   Private
    fFitting     : Boolean;
    fFloatBounds : TRect;
    fPage        : TTabSheet;
    fHome        : TPageControl;
   Public
    /// <summary>
    /// Dokuje formularz w nowym kontenerze docelowym, zapamiętując poprzednie położenie pływające.
    /// </summary>
    /// <param name="NewDockSite">Docelowy kontener dokowania lub <c>nil</c> przy przejściu w tryb pływający.</param>
    /// <param name="ARect">Prostokąt docelowy dokowania lub okna pływającego.</param>
    Procedure Dock(NewDockSite : TWinControl; ARect : TRect); Override;
    /// <summary>
    /// Przejmuje podaną zakładkę <paramref name="Page"/> i dokuje formularz w macierzystym kontrolerze <paramref name="Home"/>.
    /// </summary>
    /// <param name="Page">Zakładka, której zawartość ma być hostowana przez formularz dokowalny.</param>
    /// <param name="Home">Macierzysty komponent <c>TPageControl</c> służący jako domyślne miejsce dokowania.</param>
    Procedure Attach(Page : TTabSheet; Home : TPageControl);
    /// <summary>
    /// Przełącza formularz między stanem zadokowanym w macierzystym <c>TPageControl</c> a oknem pływającym.
    /// </summary>
    Procedure Toggle;
    /// <summary>
    /// Odtwarza stan dokowania, pozycję pływającą oraz kolejność zakładki z pliku konfiguracyjnego INI.
    /// </summary>
    /// <param name="Config">Plik konfiguracyjny zawierający sekcję <c>dock.&lt;PageName&gt;</c>.</param>
    /// <remarks>
    /// Współrzędne okna pływającego są ograniczane do bieżącego obszaru roboczego ekranu (<c>Screen.WorkAreaRect</c>).
    /// </remarks>
    Procedure Restore(Config : TCustomIniFile);
    /// <summary>
    /// Zapisuje bieżący host dokowania, wymiary okna pływającego oraz kolejność zakładki do pliku INI.
    /// </summary>
    /// <param name="Config">Docelowy plik konfiguracyjny INI.</param>
    Procedure Save(Config : TCustomIniFile);
    /// <summary>
    /// Zwraca hostowaną zakładkę z powrotem do macierzystego <c>TPageControl</c> i odłącza ją od formularza.
    /// </summary>
    /// <remarks>
    /// Wywoływane przed zniszczeniem formularza lub przywracaniem domyślnego układu interfejsu.
    /// </remarks>
    Procedure ReleasePage;
    /// <summary>
    /// Zakładka <c>TTabSheet</c> aktualnie osadzona w formularzu dokowalnym.
    /// </summary>
    /// <value>Referencja do osadzonej zakładki lub <c>nil</c> po wywołaniu <see cref="ReleasePage"/>.</value>
    Property Page : TTabSheet Read fPage;
  End;

/// <summary>
/// Zapisuje stan drzewa dokowania (<c>Host.DockManager</c>) w formacie Base64 do sekcji <c>dock.tree</c> pliku INI.
/// </summary>
/// <param name="Host">Kontener dokowania, którego menedżer dokowania ma zostać zapisany.</param>
/// <param name="Config">Docelowy plik konfiguracyjny INI.</param>
/// <remarks>
/// Jeśli <paramref name="Host"/> nie posiada przypisanego <c>DockManager</c>, procedura kończy działanie bez błędu.
/// </remarks>

 Procedure SaveDockTree(Host : TWinControl; Config : TCustomIniFile);

 /// <summary>
 /// Odtwarza strukturę drzewa dokowania kontenera <paramref name="Host"/> z sekcji <c>dock.tree</c> pliku INI.
 /// </summary>
 /// <param name="Host">Kontener dokowania, do którego ma zostać załadowany układ.</param>
 /// <param name="Config">Źródłowy plik konfiguracyjny INI.</param>
 /// <remarks>
 /// Uszkodzone lub zbyt duże wpisy (powyżej 1 MiB) są ignorowane, a niepoprawny klucz jest usuwany z konfiguracji,
 /// aby nie blokować uruchomienia aplikacji.
 /// </remarks>
 Procedure RestoreDockTree(Host : TWinControl; Config : TCustomIniFile);

Implementation

 Uses
  Vcl.ActnList, DockPreviewU, System.SysUtils, System.NetEncoding, System.Math, Vcl.ExtCtrls;
{$R *.dfm}

 Procedure SaveDockTree(Host : TWinControl; Config : TCustomIniFile);
  Var
   m : TMemoryStream;
   b : TBytes;
  Begin
   If Host.DockManager = Nil Then
    Exit;
   m := TMemoryStream.Create;
   Try
    Host.DockManager.SaveToStream(m);
    SetLength(b, m.Size);
    If Length(b) > 0 Then
     Move(m.Memory^, b[0], Length(b));
    Config.WriteString('dock.tree', Host.Name, TNetEncoding.Base64.EncodeBytesToString(b));
   Finally
    m.Free;
   End;
  End;

 Procedure RestoreDockTree(Host : TWinControl; Config : TCustomIniFile);
  Var
   m : TBytesStream;
   b : TBytes;
   s : String;
  Begin
   s := Config.ReadString('dock.tree', Host.Name, '');
   If (s = '') Or (Length(s) > 1048576) Or (Host.DockManager = Nil) Then
    Exit;
   Try
    b := TNetEncoding.Base64.DecodeStringToBytes(s);
    m := TBytesStream.Create(b);
    Try
     Host.DockManager.LoadFromStream(m);
    Finally
     m.Free;
    End;
   Except
    // Invalid local layout never prevents application startup.
    Config.DeleteKey('dock.tree', Host.Name);
   End;
  End;

 Procedure TfrmDockView.FitClient(Sender : TObject);
  Var
   i      : Integer;
   Action : TComponent;
  Begin
   If fFitting Or (fPage = Nil) Or (csDestroying In ComponentState) Then
    Exit;
   fFitting := True;
   Try
    // Tab hosts own the full client rectangle; side DockManagers own their zones.
    If (HostDockSite Is TPageControl) And (Parent Is TTabSheet) Then
     Begin
      Align := alClient;
      If (Width <> Parent.ClientWidth) Or (Height <> Parent.ClientHeight) Or (Left <> 0) Or (Top <> 0) Then
       SetBounds(0, 0, Parent.ClientWidth, Parent.ClientHeight);
     End;
    fPage.Align := alClient;
    If (fPage.Width <> ClientWidth) Or (fPage.Height <> ClientHeight) Or (fPage.Left <> 0) Or (fPage.Top <> 0) Then
     fPage.SetBounds(0, 0, ClientWidth, ClientHeight);
    fPage.Realign;
    For i := 0 To fPage.ControlCount - 1 Do
     If fPage.Controls[i] Is TFrame Then
      Begin
       Action := fPage.Controls[i].FindComponent('aWindow');
       If Action Is TAction Then
        If HostDockSite = Nil Then
         TAction(Action).ImageIndex := 1
        Else
         TAction(Action).ImageIndex := 0;
      End;
   Finally
    fFitting := False;
   End;
  End;

 Procedure TfrmDockView.StartDockPreview(Sender : TObject; Var DragObject : TDragDockObject);
  Begin
   DragObject := TWindowDragDockObject.Create(Self);
  End;

 Procedure TfrmDockView.Dock(NewDockSite : TWinControl; ARect : TRect);
  Begin
   If (HostDockSite = Nil) And (NewDockSite <> Nil) Then
    fFloatBounds := BoundsRect;
   Inherited;
   FitClient(Self);
  End;

 Procedure TfrmDockView.Attach(Page : TTabSheet; Home : TPageControl);
  Begin
   fPage            := Page;
   fHome            := Home;
   Name             := 'Dock_' + Page.Name;
   Caption          := Page.Caption;
   fFloatBounds     := BoundsRect;
   Page.PageControl := Nil;
   Page.Parent      := Self;
   Page.Align       := alClient;
   Page.Visible     := True;
   ManualDock(Home, Nil, alClient);
   Show;
   FitClient(Self);
  End;

 Procedure TfrmDockView.Toggle;
  Var
   p : TPoint;
  Begin
   If HostDockSite = fHome Then
    Begin
     p := fHome.ClientToScreen(Point(20, 20));
     If fFloatBounds.Width > 0 Then
      ManualFloat(fFloatBounds)
     Else
      ManualFloat(Rect(p.X, p.Y, p.X + 600, p.Y + 650));
    End
   Else
    ManualDock(fHome, Nil, alClient);
   Show;
  End;

 Procedure TfrmDockView.FormClose(Sender : TObject; Var Action : TCloseAction);
  Begin
   ManualDock(fHome, Nil, alClient);
   Action := caNone;
  End;

 Procedure TfrmDockView.Save(Config : TCustomIniFile);
  Var
   s : String;
   b : TRect;
  Begin
   s := 'dock.' + fPage.Name;
   If HostDockSite <> Nil Then
    Config.WriteString(s, 'host', HostDockSite.Name)
   Else
    Config.WriteString(s, 'host', '');
   If HostDockSite = Nil Then
    b := BoundsRect
   Else
    b := fFloatBounds;
   Config.WriteInteger(s, 'left', b.Left);
   Config.WriteInteger(s, 'top', b.Top);
   Config.WriteInteger(s, 'width', b.Width);
   Config.WriteInteger(s, 'height', b.Height);
   If Parent Is TTabSheet Then
    Config.WriteInteger(s, 'order', TTabSheet(Parent).PageIndex);
  End;

 Procedure TfrmDockView.Restore(Config : TCustomIniFile);
  Var
   s : String;
   h : String;
   c : TComponent;
   b : TRect;
   w : TRect;
  Begin
   s                   := 'dock.' + fPage.Name;
   fFloatBounds        := Rect(Config.ReadInteger(s, 'left', 40), Config.ReadInteger(s, 'top', 40), 0, 0);
   fFloatBounds.Right  := fFloatBounds.Left + EnsureRange(Config.ReadInteger(s, 'width', 600), 200, 32767);
   fFloatBounds.Bottom := fFloatBounds.Top + EnsureRange(Config.ReadInteger(s, 'height', 650), 150, 32767);
   h                   := Config.ReadString(s, 'host', fHome.Name);
   c                   := Owner.FindComponent(h);
   If (c Is TWinControl) And TWinControl(c).DockSite Then
    ManualDock(TWinControl(c), Nil, alClient)
   Else
    Begin
     w        := Screen.WorkAreaRect;
     b.Left   := EnsureRange(Config.ReadInteger(s, 'left', w.Left + 40), w.Left, w.Right - 200);
     b.Top    := EnsureRange(Config.ReadInteger(s, 'top', w.Top + 40), w.Top, w.Bottom - 150);
     b.Right  := b.Left + EnsureRange(Config.ReadInteger(s, 'width', 600), 200, w.Width);
     b.Bottom := b.Top + EnsureRange(Config.ReadInteger(s, 'height', 650), 150, w.Height);
     OffsetRect(b, Min(0, w.Right - b.Right), Min(0, w.Bottom - b.Bottom));
     ManualFloat(b);
    End;
   If Parent Is TTabSheet Then
    TTabSheet(Parent).PageIndex := EnsureRange(Config.ReadInteger(s, 'order', TTabSheet(Parent).PageIndex), 0, fHome.PageCount - 1);
   Show;
   FitClient(Self);
  End;

 Procedure TfrmDockView.ReleasePage;
  Begin
   OnClose      := Nil;
   fPage.Parent := Nil;
   ManualFloat(Rect(0, 0, Width, Height));
   fPage.PageControl := fHome;
   fPage             := Nil;
  End;

End.
