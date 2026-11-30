/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraA320ECAM"/> hostującą górny (E/WD)
/// i dolny (SD) wyświetlacz ECAM dla samolotów rodziny Airbus A320.
/// </summary>
Unit fraA320ECAMU;

Interface

 Uses
  System.Classes, System.Actions, System.ImageList, System.Math,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls,
  Vcl.ToolWin, Vcl.ActnList, Vcl.ImgList, FlightDatabaseU, AirbusECAMU, AirbusDataU;

 Type
  /// <summary>
  /// Ramka VCL prezentująca dwa wyświetlacze ECAM (<see cref="UpperDisplay"/> i <see cref="LowerDisplay"/>)
  /// oraz panel przycisków wyboru strony systemowej (SD) i trybu strony zarejestrowanej.
  /// </summary>
  /// <remarks>
  /// Układ paneli górnego i dolnego dostosowuje się automatycznie do proporcji okna
  /// w <see cref="FrameResize"/> (układ poziomy dla szerokich okien, pionowy dla wąskich).
  /// Wybór strony SD aktualizuje kontekst pomocy <c>LowerPanel.HelpContext</c>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraA320ECAM = Class(TFrame)
    Actions      : TActionList;
    aWindow      : TAction;
    btnAPU       : TSpeedButton;
    btnBLEED     : TSpeedButton;
    btnCOND      : TSpeedButton;
    btnCRUISE    : TSpeedButton;
    btnDOOR      : TSpeedButton;
    btnELEC      : TSpeedButton;
    btnENG       : TSpeedButton;
    btnFCTL      : TSpeedButton;
    btnFUEL      : TSpeedButton;
    btnHYD       : TSpeedButton;
    btnPRESS     : TSpeedButton;
    btnRecorded  : TSpeedButton;
    btnSTS       : TSpeedButton;
    btnWHEEL     : TSpeedButton;
    btnWindow    : TToolButton;
    DisplayPanel : TPanel;
    ImageList1   : TImageList;
    LowerPanel   : TPanel;
    lTime        : TLabel;
    PagePanel    : TFlowPanel;
    ToolBar1     : TToolBar;
    ToolButton2  : TToolButton;
    UpperPanel   : TPanel;
    /// <summary>
    /// Przelicza wysokość paska wyboru stron ECAM oraz orientację podziału
    /// między <see cref="UpperPanel"/> i <see cref="LowerPanel"/>.
    /// </summary>
    /// <param name="Sender">Obiekt zgłaszający zdarzenie zmiany rozmiaru.</param>
    Procedure FrameResize(Sender : TObject);
    /// <summary>
    /// Przełącza aktywną stronę dolnego wyświetlacza ECAM (SD) na podstawie
    /// właściwości <c>Tag</c> klikniętego przycisku <c>TSpeedButton</c>.
    /// </summary>
    /// <param name="Sender">Przycisk strony ECAM wywołujący zdarzenie.</param>
    Procedure PageClick(Sender : TObject);
   Private
    fUpper     : TAirbusEWD;
    fLower     : TAirbusSD;
    fLocalized : Boolean;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki w czasie działania.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c>.</param>
    Procedure SetParent(AParent : TWinControl); Override;
   Public
    /// <summary>
    /// Inicjalizuje ramkę oraz tworzy wewnętrzne wyświetlacze <see cref="UpperDisplay"/>
    /// i <see cref="LowerDisplay"/> (poza trybem projektowania).
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Aktualizuje oba wyświetlacze ECAM dla wskazanego punktu telemetrii,
    /// odświeża etykietę czasu <see cref="lTime"/> oraz podpowiedź źródła strony zarejestrowanej.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające serię próbek telemetrycznych.</param>
    /// <param name="Index">Indeks wybranej próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści oba wyświetlacze ECAM, przywraca tryb strony zarejestrowanej (<c>Page = -1</c>)
    /// oraz zeruje etykietę czasu.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Górny wyświetlacz ECAM (Engine/Warning Display).
    /// </summary>
    /// <value>Instancja <see cref="AirbusECAMU.TAirbusEWD"/> lub <c>nil</c> w trybie projektowania.</value>
    Property UpperDisplay : TAirbusEWD Read fUpper;
    /// <summary>
    /// Dolny wyświetlacz ECAM (System Display).
    /// </summary>
    /// <value>Instancja <see cref="AirbusECAMU.TAirbusSD"/> lub <c>nil</c> w trybie projektowania.</value>
    Property LowerDisplay : TAirbusSD Read fLower;
  End;

Implementation

 Uses
  LocalizationU;
{$R *.dfm}

 Constructor TfraA320ECAM.Create(AOwner : TComponent);
  Begin
   Inherited;
   If csDesigning In ComponentState Then
    Exit;
   DoubleBuffered := True;
   fUpper         := TAirbusEWD.Create(Self);
   fUpper.Parent  := UpperPanel;
   fUpper.Align   := alClient;
   fLower         := TAirbusSD.Create(Self);
   fLower.Parent  := LowerPanel;
   fLower.Align   := alClient;
   FrameResize(Self);
  End;

 Procedure TfraA320ECAM.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Procedure TfraA320ECAM.FrameResize(Sender : TObject);
  Var
   Cols : Integer;
  Begin
   If (Parent = Nil) Or (csDesigning In ComponentState) Or (PagePanel = Nil) Or (DisplayPanel = Nil) Or (UpperPanel = Nil) Or (LowerPanel = Nil) Then
    Exit;
   Cols             := Max(1, PagePanel.ClientWidth Div Max(1, btnRecorded.Width));
   PagePanel.Height := ((14 + Cols - 1) Div Cols) * btnRecorded.Height + 4;
   DisplayPanel.DisableAlign;
   Try
    If DisplayPanel.ClientWidth > DisplayPanel.ClientHeight * 1.8 Then
     Begin
      UpperPanel.Align := alLeft;
      UpperPanel.Width := DisplayPanel.ClientWidth Div 2;
     End
    Else
     Begin
      UpperPanel.Align  := alTop;
      UpperPanel.Height := DisplayPanel.ClientHeight Div 2;
     End;
   Finally
    DisplayPanel.EnableAlign;
   End;
  End;

 Procedure TfraA320ECAM.PageClick(Sender : TObject);
  Begin
   If (Sender Is TSpeedButton) And (fLower <> Nil) Then
    Begin
     TSpeedButton(Sender).Down := True;
     fLower.Page               := TSpeedButton(Sender).Tag;
     If fLower.Page < 0 Then
      LowerPanel.HelpContext := 739
     Else
      LowerPanel.HelpContext := 740 + fLower.Page;
    End;
  End;

 Procedure TfraA320ECAM.SetPoint(Plot : TTripPlot; Index : Integer);
  Begin
   fUpper.SetPoint(Plot, Index);
   fLower.SetPoint(Plot, Index);
   lTime.Caption    := 'A320 / ECAM  ' + fUpper.Data.Time;
   btnRecorded.Hint := fLower.Data.RecordedPageSource;
  End;

 Procedure TfraA320ECAM.Clear;
  Begin
   fUpper.Clear;
   fLower.Clear;
   fLower.Page      := -1;
   btnRecorded.Down := True;
   lTime.Caption    := '';
  End;

End.
