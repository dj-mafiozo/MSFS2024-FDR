/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraA320PFD"/> hostującą wyświetlacz
/// Primary Flight Display (PFD) dla samolotów rodziny Airbus A320.
/// </summary>
Unit fraA320PFDU;

Interface

 Uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ToolWin,
  Vcl.ImgList, Vcl.ActnList, System.Actions, System.ImageList, FlightDatabaseU, AirbusPFDU;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="AirbusPFDU.TAirbusPFD"/> wraz
  /// z paskiem narzędzi do odpinania okna i etykietą czasu próbki.
  /// </summary>
  /// <remarks>
  /// Komponent <see cref="Display"/> jest tworzony dynamicznie podczas uruchomienia
  /// aplikacji (z wyłączeniem trybu projektowania <c>csDesigning</c>) i wypełnia obszar klienta ramki.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraA320PFD = Class(TFrame)
    Actions     : TActionList;
    aWindow     : TAction;
    btnWindow   : TToolButton;
    ImageList1  : TImageList;
    lTime       : TLabel;
    ToolBar1    : TToolBar;
    ToolButton2 : TToolButton;
   Private
    fDisplay   : TAirbusPFD;
    fLocalized : Boolean;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki oraz akcję <see cref="aWindow"/>.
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
    /// Aktualizuje stan wyświetlacza PFD dla wskazanego punktu telemetrii
    /// oraz wyświetla czas próbki w <see cref="lTime"/>.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające próbki telemetryczne.</param>
    /// <param name="Index">Indeks próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści zawartość wyświetlacza PFD oraz etykietę czasu <see cref="lTime"/>.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Wewnętrzny komponent renderujący PFD Airbusa A320.
    /// </summary>
    /// <value>Instancja <see cref="AirbusPFDU.TAirbusPFD"/> lub <c>nil</c> w trybie projektowania.</value>
    Property Display : TAirbusPFD Read fDisplay;
  End;

Implementation

 Uses
  LocalizationU;
{$R *.dfm}

 Constructor TfraA320PFD.Create(AOwner : TComponent);
  Begin
   Inherited;
   If csDesigning In ComponentState Then
    Exit;
   DoubleBuffered  := True;
   fDisplay        := TAirbusPFD.Create(Self);
   fDisplay.Parent := Self;
   fDisplay.Align  := alClient;
  End;

 Procedure TfraA320PFD.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     LocalizeRoot(Self);
     aWindow.Caption := Tr('Osobne okno');
     fLocalized      := True;
    End;
  End;

 Procedure TfraA320PFD.SetPoint(Plot : TTripPlot; Index : Integer);
  Begin
   fDisplay.SetPoint(Plot, Index);
   lTime.Caption := fDisplay.Data.Time;
  End;

 Procedure TfraA320PFD.Clear;
  Begin
   fDisplay.Clear;
   lTime.Caption := '';
  End;

End.
