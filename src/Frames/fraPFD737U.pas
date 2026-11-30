/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraPFD737"/> hostującą wyświetlacz
/// Primary Flight Display (PFD) dla samolotów Boeing 737.
/// </summary>
Unit fraPFD737U;

Interface

 Uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ToolWin,
  Vcl.ImgList, Vcl.ActnList, System.Actions, System.ImageList, FlightDatabaseU, Boeing737PFDU;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="Boeing737PFDU.TPFD737Display"/>
  /// wraz z paskiem narzędzi do odpinania okna i etykietą czasu próbki.
  /// </summary>
  /// <remarks>
  /// Komponent <see cref="Display"/> jest tworzony dynamicznie w czasie uruchomienia
  /// (z pominięciem trybu projektowania <c>csDesigning</c>) i wyrównany do obszaru klienta ramki.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraPFD737 = Class(TFrame)
    Actions     : TActionList;
    aWindow     : TAction;
    btnWindow   : TToolButton;
    ImageList1  : TImageList;
    lTime       : TLabel;
    ToolBar1    : TToolBar;
    ToolButton2 : TToolButton;
   Private
    fDisplay   : TPFD737Display;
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
    /// Aktualizuje stan wyświetlacza PFD 737 dla wskazanego punktu telemetrii
    /// i wyświetla czas próbki w <see cref="lTime"/>.
    /// </summary>
    /// <param name="Plot">Dane wykresu lotu zawierające serię próbek telemetrycznych.</param>
    /// <param name="Index">Indeks wybranej próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer);
    /// <summary>
    /// Czyści stan wyświetlacza PFD 737 oraz etykietę czasu <see cref="lTime"/>.
    /// </summary>
    Procedure   Clear;
    /// <summary>
    /// Wewnętrzny komponent renderujący PFD Boeinga 737.
    /// </summary>
    /// <value>Instancja <see cref="Boeing737PFDU.TPFD737Display"/> lub <c>nil</c> w trybie projektowania.</value>
    Property Display : TPFD737Display Read fDisplay;
  End;

Implementation

 Uses
  LocalizationU;
{$R *.dfm}

 Constructor TfraPFD737.Create(AOwner : TComponent);
  Begin
   Inherited;
   If csDesigning In ComponentState Then
    Exit;
   DoubleBuffered  := True;
   fDisplay        := TPFD737Display.Create(Self);
   fDisplay.Parent := Self;
   fDisplay.Align  := alClient;
  End;

 Procedure TfraPFD737.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized And Not(csDesigning In ComponentState) Then
    Begin
     LocalizeRoot(Self);
     aWindow.Caption := Tr('Osobne okno');
     fLocalized      := True;
    End;
  End;

 Procedure TfraPFD737.SetPoint(Plot : TTripPlot; Index : Integer);
  Begin
   fDisplay.SetPoint(Plot, Index);
   lTime.Caption := fDisplay.State.Time;
  End;

 Procedure TfraPFD737.Clear;
  Begin
   fDisplay.Clear;
   lTime.Caption := '';
  End;

End.
