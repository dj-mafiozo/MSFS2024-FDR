{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraMap"/> hostującą interaktywną mapę lotu.
/// </summary>
Unit fraMapU;

Interface

 Uses
  System.Classes, System.Types, System.Actions, Vcl.Controls, Vcl.Forms,
  Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ToolWin, Vcl.ImgList, Vcl.ActnList,
  LocalizationU, i18nLocalizer, FlightMapU, i18nCore, System.ImageList;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="FlightMapU.TFlightMap"/> w panelu
  /// <see cref="MapHost"/> wraz z paskiem narzędzi do otwierania widoku w osobnym oknie.
  /// </summary>
  /// <remarks>
  /// Komponent <see cref="Map"/> jest tworzony w konstruktorze <see cref="Create"/>
  /// i wypełnia obszar panelu <see cref="MapHost"/>. Akcje paska narzędzi podpinane są
  /// przez <see cref="BindActions"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraMap = Class(TFrame)
    Actions       : TActionList;
    aMapWindow    : TAction;
    AppTranslator : TTranslator;
    btnMapWindow  : TToolButton;
    ImageList     : TImageList;
    MapHost       : TPanel;
    ToolBar6      : TToolBar;
    /// <summary>
    /// Deleguje żądanie otwarcia mapy w osobnym oknie do procedury podpiętej przez <see cref="BindActions"/>.
    /// </summary>
    /// <param name="Sender">Akcja lub przycisk wywołujący zdarzenie.</param>
    Procedure WindowExecute(Sender : TObject);
   Private
    fLocalized : Boolean;
    fOnWindow  : TNotifyEvent;
    fMap       : TFlightMap;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c>.</param>
    Procedure SetParent(AParent : TWinControl); Override;
   Public
    /// <summary>
    /// Inicjalizuje ramkę i tworzy wewnętrzny komponent mapy <see cref="Map"/>
    /// osadzony w <see cref="MapHost"/>.
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Wiąże zewnętrzne procedury obsługi akcji otwierania osobnego okna oraz aktualizacji stanu akcji.
    /// </summary>
    /// <param name="WindowAction">Procedura wywoływana po wykonaniu akcji <see cref="aMapWindow"/>.</param>
    /// <param name="UpdateAction">Zdarzenie <c>OnUpdate</c> przypisywane do listy akcji <see cref="Actions"/>.</param>
    Procedure   BindActions(WindowAction : TNotifyEvent; UpdateAction : TActionEvent);
    /// <summary>
    /// Wewnętrzny komponent renderujący trasę i położenie statku powietrznego na mapie.
    /// </summary>
    /// <value>Instancja <see cref="FlightMapU.TFlightMap"/> utworzona przez ramkę.</value>
    Property Map : TFlightMap Read fMap;
  End;

Implementation

{$R *.dfm}

 Procedure TfraMap.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Constructor TfraMap.Create(AOwner : TComponent);
  Begin
   Inherited;
   fMap        := TFlightMap.Create(Self);
   fMap.Parent := MapHost;
   fMap.Align  := alClient;
  End;

 Procedure TfraMap.BindActions(WindowAction : TNotifyEvent; UpdateAction : TActionEvent);
  Begin
   fOnWindow        := WindowAction;
   Actions.OnUpdate := UpdateAction;
  End;

 Procedure TfraMap.WindowExecute(Sender : TObject);
  Begin
   If Assigned(fOnWindow) Then
    fOnWindow(Sender);
  End;

End.
