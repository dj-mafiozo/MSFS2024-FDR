{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraEngines"/> hostującą uniwersalny
/// panel przyrządów silnikowych dla różnych typów statków powietrznych.
/// </summary>
Unit fraEnginesU;

Interface

 Uses
  System.Classes, System.Actions, Vcl.ActnList, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  FlightDatabaseU, EngineGaugesU, LocalizationU, Vcl.ComCtrls, Vcl.ToolWin,
  System.ImageList, Vcl.ImgList;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="EngineGaugesU.TEngineGauges"/>
  /// z paskiem narzędzi i etykietą rodzaju przyrządów oraz czasu próbki.
  /// </summary>
  /// <remarks>
  /// Komponent <see cref="Display"/> jest tworzony dynamicznie w czasie uruchomienia
  /// (z pominięciem trybu projektowania <c>csDesigning</c>) i wypełnia obszar klienta ramki.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraEngines = Class(TFrame)
    Actions     : TActionList;
    aWindow     : TAction;
    btnWindow   : TToolButton;
    ImageList1  : TImageList;
    lTime       : TLabel;
    ToolBar1    : TToolBar;
    ToolButton2 : TToolButton;
    /// <summary>
    /// Obsługuje zmianę rozmiaru ramki, wymuszając przerysowanie przyrządów silnikowych.
    /// </summary>
    /// <param name="Sender">Obiekt zgłaszający zdarzenie zmiany rozmiaru.</param>
    Procedure FrameResize(Sender : TObject);
   Private
    fLocalized : Boolean;
    fDisplay   : TEngineGauges;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki w czasie działania.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c>.</param>
    Procedure SetParent(AParent : TWinControl); Override;
   Public
    /// <summary>
    /// Inicjalizuje ramkę i tworzy wewnętrzny wyświetlacz <see cref="Display"/>
    /// (poza trybem projektowania).
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Ustawia bieżący punkt telemetrii na wyświetlaczu silnikowym oraz aktualizuje
    /// nagłówek <see cref="lTime"/> nazwą profilu przyrządów i czasem próbki.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające serię próbek telemetrycznych.</param>
    /// <param name="Index">Indeks wybranej próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści stan wyświetlacza silnikowego oraz etykietę czasu <see cref="lTime"/>.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Wewnętrzny komponent renderujący wskaźniki silnikowe.
    /// </summary>
    /// <value>Instancja <see cref="EngineGaugesU.TEngineGauges"/> lub <c>nil</c> w trybie projektowania.</value>
    Property Display : TEngineGauges Read fDisplay;
  End;

Implementation

 Uses
  InstrumentDataU;
{$R *.dfm}

// Direct TFrame ancestry keeps inline-frame loading compatible with the IDE.

 Procedure TfraEngines.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Constructor TfraEngines.Create(AOwner : TComponent);
  Begin
   Inherited;
   If csDesigning In ComponentState Then
    Exit;
   DoubleBuffered  := True;
   fDisplay        := TEngineGauges.Create(Self);
   fDisplay.Parent := Self;
   fDisplay.Align  := alClient;
   fDisplay.Left   := 0;
   fDisplay.Top    := 0;
   FrameResize(Self);
  End;

 Procedure TfraEngines.SetPoint(Plot : TTripPlot; Index : Integer);
  Var
   Profile : TInstrumentProfile;
  Begin
   fDisplay.SetPoint(Plot, Index);
   Profile := fDisplay.Profile;
   If fDisplay.IsB38M Then
    lTime.Caption := 'B38M / EICAS  ' + fDisplay.Time
   Else
    lTime.Caption := InstrumentKindName(Profile.Kind) + '  ' + fDisplay.Time;
   FrameResize(Self);
  End;

 Procedure TfraEngines.Clear;
  Begin
   fDisplay.Clear;
   lTime.Caption := '';
  End;

 Procedure TfraEngines.FrameResize(Sender : TObject);
  Begin
   If fDisplay <> Nil Then
    fDisplay.Invalidate;
  End;

End.
