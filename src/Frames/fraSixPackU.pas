{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraSixPack"/> hostującą klasyczny zestaw
/// sześciu podstawowych przyrządów pilotażowych (Six-Pack) oraz opcjonalny kompaktowy panel silnikowy.
/// </summary>
Unit fraSixPackU;

Interface

 Uses
  System.Classes, System.Actions, Vcl.ActnList, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  FlightDatabaseU, SixPackU, LocalizationU, EngineGaugesU, InstrumentDataU,
  System.ImageList, Vcl.ImgList, Vcl.ComCtrls, Vcl.ToolWin;

 Type
  /// <summary>
  /// Ramka VCL osadzająca wyświetlacz <see cref="SixPackU.TSixPackDisplay"/> oraz
  /// opcjonalny dolny pasek wskaźników silnikowych <see cref="EngineGaugesU.TEngineGauges"/>
  /// dla samolotów lotnictwa ogólnego (GA).
  /// </summary>
  /// <remarks>
  /// Dolny panel silnikowy jest pokazywany automatycznie przy wywołaniu <see cref="SetPoint"/>,
  /// gdy <see cref="ShowEmbeddedEngines"/> ma wartość <c>True</c>, a profil przyrządów
  /// należy do kategorii GA (<c>ikGaAnalog</c> lub <c>ikGaGlass</c>) i posiada co najmniej jeden silnik.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraSixPack = Class(TFrame)
    ToolBar1    : TToolBar;
    btnWindow   : TToolButton;
    ToolButton2 : TToolButton;
    ImageList1  : TImageList;
    lTime       : TLabel;
    Actions     : TActionList;
    aWindow     : TAction;
   Private
    fLocalized           : Boolean;
    fShowEmbeddedEngines : Boolean;
    fDisplay             : TSixPackDisplay;
    fEngines             : TEngineGauges;
    Procedure SetShowEmbeddedEngines(Value : Boolean);
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki oraz akcję <see cref="aWindow"/>.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c>.</param>
    Procedure SetParent(AParent : TWinControl); Override;
   Public
    /// <summary>
    /// Inicjalizuje ramkę oraz tworzy wewnętrzne komponenty <see cref="Display"/>
    /// i kompaktowego panelu silnikowego (poza trybem projektowania).
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Ustawia bieżący punkt telemetrii na wyświetlaczu Six-Pack, warunkowo aktualizuje
    /// wbudowane wskaźniki silnikowe oraz odświeża etykietę czasu <see cref="lTime"/>.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające serię próbek telemetrycznych lub <c>nil</c>.</param>
    /// <param name="Index">Indeks wybranej próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści przyrządy pilotażowe i silnikowe, ukrywa panel silnikowy oraz zeruje etykietę czasu.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Wewnętrzny komponent renderujący sześć podstawowych przyrządów pilotażowych.
    /// </summary>
    /// <value>Instancja <see cref="SixPackU.TSixPackDisplay"/> lub <c>nil</c> w trybie projektowania.</value>
    Property Display : TSixPackDisplay Read fDisplay;
    /// <summary>
    /// Określa, czy ramka może wyświetlać wbudowany kompaktowy panel wskaźników silnikowych
    /// poniżej przyrządów Six-Pack dla samolotów GA.
    /// </summary>
    /// <value><c>True</c> (domyślnie), aby pokazywać wbudowane wskaźniki silnikowe; <c>False</c>, aby je ukryć.</value>
    Property ShowEmbeddedEngines : Boolean Read fShowEmbeddedEngines Write SetShowEmbeddedEngines;
  End;

Implementation

{$R *.dfm}

// Direct TFrame ancestry keeps inline-frame loading compatible with the IDE.

 Procedure TfraSixPack.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     aWindow.Caption := Tr('Osobne okno');
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Procedure TfraSixPack.SetShowEmbeddedEngines(Value : Boolean);
  Begin
   fShowEmbeddedEngines := Value;
   If Not Value And (fEngines <> Nil) Then
    fEngines.Visible := False;
  End;

 Constructor TfraSixPack.Create(AOwner : TComponent);
  Begin
   Inherited;
   If csDesigning In ComponentState Then
    Exit;
   fShowEmbeddedEngines := True;
   DoubleBuffered       := True;
   fDisplay             := TSixPackDisplay.Create(Self);
   fDisplay.Parent      := Self;
   fDisplay.Align       := alClient;
   fEngines             := TEngineGauges.Create(Self);
   fEngines.Parent      := Self;
   fEngines.Align       := alBottom;
   fEngines.Height      := 145;
   fEngines.Compact     := True;
   fEngines.Visible     := False;
  End;

 Procedure TfraSixPack.SetPoint(Plot : TTripPlot; Index : Integer);
  Var
   Profile : TInstrumentProfile;
  Begin
   fDisplay.SetPoint(Plot, Index);
   Profile          := InstrumentProfile(Plot, Index);
   fEngines.Visible := fShowEmbeddedEngines And (Plot <> Nil) And (Profile.EngineCount > 0) And (Profile.Kind In [ikGaAnalog, ikGaGlass]);
   If fEngines.Visible Then
    fEngines.SetPoint(Plot, Index)
   Else
    fEngines.Clear;
   lTime.Caption := fDisplay.State.Time;
  End;

 Procedure TfraSixPack.Clear;
  Begin
   fDisplay.Clear;
   fEngines.Clear;
   fEngines.Visible := False;
   lTime.Caption    := '';
  End;

End.
