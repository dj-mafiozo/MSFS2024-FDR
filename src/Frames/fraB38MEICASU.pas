{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraB38MEICAS"/> hostującą wyświetlacz
/// parametrów silnikowych EICAS dla Boeinga 737 MAX (B38M).
/// </summary>
Unit fraB38MEICASU;

Interface

 Uses
  System.Classes, System.Actions, Vcl.ActnList, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  FlightDatabaseU, EngineGaugesU, LocalizationU, Vcl.ComCtrls, Vcl.ToolWin,
  System.ImageList, Vcl.ImgList;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="EngineGaugesU.TEngineGauges"/>
  /// w trybie wyświetlania EICAS B38M wraz z paskiem narzędzi i etykietą czasu próbki.
  /// </summary>
  /// <remarks>
  /// Komponent <see cref="Display"/> jest tworzony dynamicznie w czasie uruchomienia
  /// (z pominięciem trybu projektowania <c>csDesigning</c>) i wyrównany do obszaru klienta ramki.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraB38MEICAS = Class(TFrame)
    Actions     : TActionList;
    aWindow     : TAction;
    btnWindow   : TToolButton;
    ImageList1  : TImageList;
    lTime       : TLabel;
    ToolBar1    : TToolBar;
    ToolButton2 : TToolButton;
    /// <summary>
    /// Obsługuje zmianę rozmiaru ramki, wymuszając odświeżenie wyświetlacza silnikowego.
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
    /// Inicjalizuje ramkę oraz tworzy wewnętrzny wyświetlacz <see cref="Display"/>
    /// (poza trybem projektowania).
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Ustawia bieżący punkt telemetrii do wyświetlenia na przyrządach EICAS
    /// i aktualizuje nagłówek z czasem próbki.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające serię próbek telemetrycznych.</param>
    /// <param name="Index">Indeks wybranej próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści stan wyświetlacza silnikowego oraz etykietę czasu <see cref="lTime"/>.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Wewnętrzny komponent renderujący wskaźniki silnikowe EICAS.
    /// </summary>
    /// <value>Instancja <see cref="EngineGaugesU.TEngineGauges"/> utworzona przez ramkę lub <c>nil</c> w trybie projektowania.</value>
    Property Display : TEngineGauges Read fDisplay;
  End;

Implementation

 Uses
  InstrumentDataU;
{$R *.dfm}

// Direct TFrame ancestry keeps inline-frame loading compatible with the IDE.

 Procedure TfraB38MEICAS.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Constructor TfraB38MEICAS.Create(AOwner : TComponent);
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

 Procedure TfraB38MEICAS.SetPoint(Plot : TTripPlot; Index : Integer);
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

 Procedure TfraB38MEICAS.Clear;
  Begin
   fDisplay.Clear;
   lTime.Caption := '';
  End;

 Procedure TfraB38MEICAS.FrameResize(Sender : TObject);
  Begin
   If fDisplay <> Nil Then
    fDisplay.Invalidate;
  End;

End.
