{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraGraph"/> hostującą wykresy parametrów
/// lotu wraz z narzędziami powiększania, konfiguracji i odpinania okna.
/// </summary>
Unit fraGraphU;

Interface

 Uses
  System.SysUtils, System.Classes, System.Types, System.Actions, Vcl.Controls, Vcl.Forms,
  Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ToolWin, Vcl.ImgList, Vcl.ActnList,
  LocalizationU, i18nLocalizer, FlightChartsU, i18nCore, System.ImageList;

 Type
  /// <summary>
  /// Ramka VCL osadzająca komponent <see cref="FlightChartsU.TFlightCharts"/> w przewijanym
  /// kontenerze <see cref="ChartsHost"/> wraz z paskiem narzędzi (zoom, pełny widok, konfiguracja, osobne okno).
  /// </summary>
  /// <remarks>
  /// Obsługuje kółko myszy w <see cref="Wheel"/>: zwykłe przewijanie przesuwa kontener w pionie,
  /// natomiast przewijanie z wciśniętym klawiszem <c>Ctrl</c> przybliża lub oddala oś czasu wykresów.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraGraph = Class(TFrame)
    aChartsConfigure   : TAction;
    Actions            : TActionList;
    aFullView          : TAction;
    aGraphWindow       : TAction;
    AppTranslator      : TTranslator;
    aZoomIn            : TAction;
    aZoomOut           : TAction;
    btnChartsConfigure : TToolButton;
    btnFullView        : TToolButton;
    btnGraphWindow     : TToolButton;
    btnZoomIn          : TToolButton;
    btnZoomOut         : TToolButton;
    ChartsHost         : TScrollBox;
    ImageList          : TImageList;
    lView              : TLabel;
    Separator1         : TToolButton;
    Separator2         : TToolButton;
    Separator3         : TToolButton;
    ToolBar2           : TToolBar;
    /// <summary>
    /// Przywraca niestandardowy napis etykiety <see cref="lView"/> po zmianie języka interfejsu.
    /// </summary>
    /// <param name="Sender">Komponent tłumaczący zgłaszający zdarzenie.</param>
    Procedure TranslateView(Sender : TObject);
    /// <summary>
    /// Obsługuje kółko myszy nad obszarem <see cref="ChartsHost"/>, wykonując przewijanie
    /// pionowe lub zmianę powiększenia wykresów przy wciśniętym klawiszu <c>Ctrl</c>.
    /// </summary>
    /// <param name="Sender">Kontrolka zgłaszająca zdarzenie kółka myszy.</param>
    /// <param name="Shift">Stan klawiszy modyfikujących (np. <c>ssCtrl</c>).</param>
    /// <param name="WheelDelta">Przesunięcie kółka myszy (wielokrotność <c>120</c>).</param>
    /// <param name="MousePos">Pozycja kursora myszy we współrzędnych ekranu.</param>
    /// <param name="Handled">Flaga informująca, czy zdarzenie zostało obsłużone.</param>
    Procedure Wheel(Sender : TObject; Shift : TShiftState; WheelDelta : Integer; MousePos : TPoint; Var Handled : Boolean);
    /// <summary>
    /// Deleguje żądanie otwarcia wykresów w osobnym oknie do procedury podpiętej przez <see cref="BindActions"/>.
    /// </summary>
    /// <param name="Sender">Akcja lub przycisk wywołujący zdarzenie.</param>
    Procedure WindowExecute(Sender : TObject);
    /// <summary>
    /// Wykonuje przybliżenie, oddalenie lub reset widoku wykresów w zależności od wywołującego przycisku/akcji.
    /// </summary>
    /// <param name="Sender">Akcja lub przycisk paska narzędzi (<see cref="aZoomIn"/>, <see cref="aZoomOut"/>, <see cref="aFullView"/>).</param>
    Procedure ZoomChart(Sender : TObject);
    /// <summary>
    /// Deleguje żądanie otwarcia konfiguracji wykresów do procedury podpiętej przez <see cref="BindActions"/>.
    /// </summary>
    /// <param name="Sender">Akcja lub przycisk wywołujący zdarzenie.</param>
    Procedure ConfigureExecute(Sender : TObject);
   Private
    fLocalized   : Boolean;
    fOnWindow    : TNotifyEvent;
    fOnConfigure : TNotifyEvent;
    fViewCaption : String;
    fCharts      : TFlightCharts;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c>.</param>
    Procedure SetParent(AParent : TWinControl); Override;
   Public
    /// <summary>
    /// Inicjalizuje ramkę i tworzy wewnętrzny komponent wykresów <see cref="Charts"/>
    /// osadzony w <see cref="ChartsHost"/>.
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu zarządzający jego czasem życia.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Wiąże zewnętrzne procedury obsługi konfiguracji wykresów, otwierania osobnego okna
    /// oraz aktualizacji stanu akcji.
    /// </summary>
    /// <param name="ConfigureCharts">Procedura wywoływana po wykonaniu akcji <see cref="aChartsConfigure"/>.</param>
    /// <param name="WindowAction">Procedura wywoływana po wykonaniu akcji <see cref="aGraphWindow"/>.</param>
    /// <param name="UpdateAction">Zdarzenie <c>OnUpdate</c> przypisywane do listy akcji <see cref="Actions"/>.</param>
    Procedure   BindActions(ConfigureCharts, WindowAction : TNotifyEvent; UpdateAction : TActionEvent);
    /// <summary>
    /// Ustawia tekst etykiety zakresu/widoku <see cref="lView"/> i zapamiętuje go na potrzeby ponownego tłumaczenia.
    /// </summary>
    /// <param name="Text">Nowy napis informacyjny widoku wykresów.</param>
    Procedure   SetViewCaption(Const Text : String);
    /// <summary>
    /// Wewnętrzny komponent renderujący zsynchronizowane wykresy telemetrii lotu.
    /// </summary>
    /// <value>Instancja <see cref="FlightChartsU.TFlightCharts"/> utworzona przez ramkę.</value>
    Property Charts : TFlightCharts Read fCharts;
  End;

Implementation

{$R *.dfm}

 Procedure TfraGraph.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

 Constructor TfraGraph.Create(AOwner : TComponent);
  Begin
   Inherited;
   fCharts        := TFlightCharts.Create(Self);
   fCharts.Parent := ChartsHost;
   fCharts.Align  := alTop;
  End;

 Procedure TfraGraph.BindActions(ConfigureCharts, WindowAction : TNotifyEvent; UpdateAction : TActionEvent);
  Begin
   fOnWindow        := WindowAction;
   Actions.OnUpdate := UpdateAction;
   fOnConfigure     := ConfigureCharts;
  End;

 Procedure TfraGraph.WindowExecute(Sender : TObject);
  Begin
   If Assigned(fOnWindow) Then
    fOnWindow(Sender);
  End;

 Procedure TfraGraph.ConfigureExecute(Sender : TObject);
  Begin
   If Assigned(fOnConfigure) Then
    fOnConfigure(Sender);
  End;

 Procedure TfraGraph.ZoomChart(Sender : TObject);
  Begin
   If (Sender = aZoomIn) Or (Sender = btnZoomIn) Then
    fCharts.Zoom(0.5)
   Else If (Sender = aZoomOut) Or (Sender = btnZoomOut) Then
    fCharts.Zoom(2)
   Else
    fCharts.ResetView;
  End;

 Procedure TfraGraph.SetViewCaption(Const Text : String);
  Begin
   fViewCaption  := Text;
   lView.Caption := Text;
  End;

 Procedure TfraGraph.TranslateView(Sender : TObject);
  Begin
   If fViewCaption <> '' Then
    lView.Caption := fViewCaption;
  End;

 Procedure TfraGraph.Wheel(Sender : TObject; Shift : TShiftState; WheelDelta : Integer; MousePos : TPoint; Var Handled : Boolean);
  Var
   p : TPoint;
  Begin
   If Handled Or (fCharts = Nil) Or Not ChartsHost.Showing Then
    Exit;
   p := ChartsHost.ScreenToClient(MousePos);
   If Not PtInRect(ChartsHost.ClientRect, p) Then
    Exit;
   If ssCtrl In Shift Then
    Begin
     If WheelDelta > 0 Then
      fCharts.Zoom(0.8)
     Else
      fCharts.Zoom(1.25);
    End
   Else
    ChartsHost.VertScrollBar.Position := ChartsHost.VertScrollBar.Position - Round(WheelDelta / 120 * 100);
   Handled                            := True;
  End;

End.
