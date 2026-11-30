{$StackFrames On}
/// <summary>
/// Jednostka okna ustawień aplikacji MSFS2024-FDR oraz pomocniczego odczytu okna czasowego analizy AI.
/// </summary>
Unit frmSettingsU;

Interface

 Uses
  UIFontsU, Vcl.Graphics, System.Types, LocalizationU, i18nLocalizer, i18nCore, Winapi.Windows, System.Classes, System.SysUtils,
  System.IniFiles, System.Math, System.StrUtils, Vcl.ComCtrls, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Vcl.Samples.Spin, Vcl.ExtCtrls,
  OllamaAnalysisU, ParameterNamesU, Vcl.ValEdit, Vcl.Grids;

 Type
  /// <summary>
  /// Modalne okno konfiguracji obejmujące język interfejsu, jednostki wyświetlania, okna analizy AI,
  /// dostawców modeli (Codex, Gemini, Ollama), ustawienia przyrządów, trybu Ghost oraz opcje diagnostyczne.
  /// </summary>
  /// <remarks>
  /// Wczytanie bieżących ustawień realizuje <see cref="Load"/>, a ich utrwalenie w pliku INI oraz zastosowanie
  /// języka i jednostek — <see cref="Save"/>. Lista modeli Ollama pobierana jest asynchronicznie w wątku
  /// <c>TOllamaModelsThread</c> i monitorowana przez <c>ModelsTimer</c>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmSettings = Class(TLocalizedForm)
    GhostPage            : TTabSheet;
    lGhostHz             : TLabel;
    seGhostHz            : TSpinEdit;
    lGhostVMR            : TLabel;
    eGhostVMR            : TEdit;
    AppTranslator        : TTranslator;
    SettingsPages        : TPageControl;
    UnitsPage            : TTabSheet;
    DebugPage            : TTabSheet;
    cbB38MFD             : TCheckBox;
    cbB38MAoA            : TCheckBox;
    cbB38MInfo           : TCheckBox;
    cbB38MInfoLeft       : TCheckBox;
    lInstrumentOverride  : TLabel;
    cbInstrumentOverride : TComboBox;
    UnitsEditor          : TValueListEditor;
    GeneralPage          : TTabSheet;
    AnalysisPage         : TTabSheet;
    AIPage               : TTabSheet;
    ProviderPages        : TPageControl;
    CodexPage            : TTabSheet;
    GeminiPage           : TTabSheet;
    OllamaPage           : TTabSheet;
    LanguageLabel        : TLabel;
    cbLanguage           : TComboBox;
    seBefore             : TSpinEdit;
    seAfter              : TSpinEdit;
    seLandingBefore      : TSpinEdit;
    seLandingAfter       : TSpinEdit;
    lStartWindow         : TLabel;
    lLandingWindow       : TLabel;
    lBefore              : TLabel;
    lAfter               : TLabel;
    lLandingBefore       : TLabel;
    lLandingAfter        : TLabel;
    lOllamaURL           : TLabel;
    lOllamaModel         : TLabel;
    lOllamaContext       : TLabel;
    seOllamaContext      : TSpinEdit;
    eOllamaURL           : TEdit;
    cbOllamaModel        : TComboBox;
    btnOllamaRefresh     : TButton;
    ModelsTimer          : TTimer;
    lProvider            : TLabel;
    lCodexPath           : TLabel;
    lCodexModel          : TLabel;
    lGeminiModel         : TLabel;
    lKey                 : TLabel;
    lTimeout             : TLabel;
    lHelp                : TLabel;
    cbProvider           : TComboBox;
    eCodexPath           : TEdit;
    eCodexModel          : TEdit;
    eGeminiModel         : TEdit;
    eGeminiKey           : TEdit;
    seTimeout            : TSpinEdit;
    btnOK                : TButton;
    btnCancel            : TButton;
    btnResetLayout       : TButton;
    cbAutomaticUpdates   : TCheckBox;
    btnCheckUpdates      : TButton;
    btnChangeLog         : TButton;
    /// <summary>
    /// Obsługuje kliknięcie przycisku sprawdzania aktualizacji (w wydaniu portable pozostawia żądanie nieaktywne).
    /// </summary>
    /// <param name="Sender">Przycisk <c>btnCheckUpdates</c>.</param>
    Procedure CheckUpdatesClick(Sender : TObject);
    /// <summary>
    /// Otwiera okno historii zmian aplikacji (<see cref="frmChangeLogU.ShowChangeLog"/>).
    /// </summary>
    /// <param name="Sender">Przycisk <c>btnChangeLog</c>.</param>
    Procedure ChangeLogClick(Sender : TObject);
    /// <summary>
    /// Rysuje pozycję listy wyboru języka z użyciem czcionki właściwej dla danej lokalizacji i kierunku pisma RTL.
    /// </summary>
    /// <param name="Control">Lista rozwijana <c>cbLanguage</c>.</param>
    /// <param name="Index">Indeks rysowanej pozycji.</param>
    /// <param name="Rect">Prostokąt obszaru rysowania elementu.</param>
    /// <param name="State">Stan rysowania elementu.</param>
    Procedure LanguageDrawItem(Control : TWinControl; Index : Integer; Rect : TRect; State : TOwnerDrawState);
    /// <summary>
    /// Uruchamia asynchroniczne pobieranie listy dostępnych modeli z serwera Ollama pod adresem z <c>eOllamaURL</c>.
    /// </summary>
    /// <param name="Sender">Kontrolka wywołująca odświeżenie.</param>
    Procedure RefreshOllamaModels(Sender : TObject);
    /// <summary>
    /// Sprawdza zakończenie wątku pobierania modeli Ollama i aktualizuje listę <c>cbOllamaModel</c> oraz komunikat statusu.
    /// </summary>
    /// <param name="Sender">Timer <c>ModelsTimer</c>.</param>
    Procedure ModelsTick(Sender : TObject);
    /// <summary>
    /// Przełącza zakładkę konfiguracji wybranego dostawcy AI i uruchamia odświeżenie modeli przy wyborze Ollama.
    /// </summary>
    /// <param name="Sender">Lista <c>cbProvider</c>.</param>
    Procedure ModelsActivate(Sender : TObject);
   Private
    fUpdateRequested : Boolean;
    fModelsThread    : TOllamaModelsThread;
    fModelsURL       : String;
    fRefreshPending  : Boolean;
   Public
    /// <summary>
    /// Informuje, czy użytkownik zażądał sprawdzenia aktualizacji podczas sesji okna ustawień.
    /// </summary>
    /// <value><c>True</c>, jeśli zażądano aktualizacji; w wydaniu portable zawsze <c>False</c>.</value>
    Property UpdateRequested : Boolean Read fUpdateRequested;
    /// <summary>
    /// Zatrzymuje timer oraz ewentualny wątek pobierania modeli Ollama i zwalnia zasoby formularza.
    /// </summary>
    Destructor Destroy; Override;
    /// <summary>
    /// Wczytuje wszystkie sekcje ustawień z pliku konfiguracyjnego INI do kontrolek formularza.
    /// </summary>
    /// <param name="Config">Źródłowy obiekt <c>TMemIniFile</c> z bieżącą konfiguracją aplikacji.</param>
    Procedure  Load(Config : TMemIniFile);
    /// <summary>
    /// Zapisuje wartości kontrolek formularza do pliku INI, utrwala plik i stosuje zmiany jednostek oraz języka.
    /// </summary>
    /// <param name="Config">Docelowy obiekt <c>TMemIniFile</c> do aktualizacji.</param>
    Procedure  Save(Config : TMemIniFile);
  End;

/// <summary>
/// Odczytuje z konfiguracji zakres okna czasowego (przed i po zdarzeniu) używanego w analizie AI startu lub lądowania.
/// </summary>
/// <param name="Config">Plik konfiguracyjny INI zawierający sekcję <c>ai</c>.</param>
/// <param name="Landing"><c>True</c> dla okna analizy lądowania (domyślnie 180 s przed, 30 s po); <c>False</c> dla startu (domyślnie 60 s przed, 30 s po).</param>
/// <param name="BeforeSeconds">Zwracana liczba sekund przed zdarzeniem, ograniczona do przedziału 1..300.</param>
/// <param name="AfterSeconds">Zwracana liczba sekund po zdarzeniu, ograniczona do przedziału 1..300.</param>

 Procedure ReadAnalysisWindow(Config : TMemIniFile; Landing : Boolean; Out BeforeSeconds, AfterSeconds : Integer);

Implementation

 Uses
  frmChangeLogU;
{$R *.dfm}

 Procedure TfrmSettings.CheckUpdatesClick(Sender : TObject);
  Begin
   // Portable release: the Setup EXE is a notice-only stub.
   fUpdateRequested := False;
  End;

 Procedure TfrmSettings.ChangeLogClick(Sender : TObject);
  Begin
   ShowChangeLog(Self);
  End;

 Procedure TfrmSettings.LanguageDrawItem(Control : TWinControl; Index : Integer; Rect : TRect; State : TOwnerDrawState);
  Var
   Code  : String;
   Text  : String;
   Flags : Cardinal;
  Begin
   If Index < 0 Then
    Exit;
   Code := Language;
   If (Index > 0) And (Index <= UILanguageCount) Then
    Code := UILanguageLocales[Index - 1];
   cbLanguage.Canvas.FillRect(Rect);
   cbLanguage.Canvas.Font.Assign(cbLanguage.Font);
   cbLanguage.Canvas.Font.Name := LocaleFontName(Code);
   Text                        := cbLanguage.Items[Index];
   InflateRect(Rect, -4, 0);
   Flags := DT_SINGLELINE Or DT_VCENTER Or DT_NOPREFIX;
   If (Copy(Code, 1, 2) = 'ar') Or (Copy(Code, 1, 2) = 'he') Then
    Flags := Flags Or DT_RTLREADING;
   DrawText(cbLanguage.Canvas.Handle, PChar(Text), Length(Text), Rect, Flags);
  End;

 Destructor TfrmSettings.Destroy;
  Begin
   If ModelsTimer <> Nil Then
    ModelsTimer.Enabled := False;
   If fModelsThread <> Nil Then
    Begin
     fModelsThread.Terminate;
     fModelsThread.Free;
    End;
   Inherited;
  End;

 Procedure TfrmSettings.ModelsActivate(Sender : TObject);
  Begin
   ProviderPages.ActivePageIndex := cbProvider.ItemIndex;
   If cbProvider.ItemIndex = 2 Then
    RefreshOllamaModels(Sender);
  End;

 Procedure TfrmSettings.RefreshOllamaModels(Sender : TObject);
  Var
   Selected : String;
  Begin
   If fModelsThread <> Nil Then
    Begin
     fRefreshPending := True;
     fModelsThread.Terminate;
     Exit;
    End;
   fRefreshPending := False;
   fModelsURL      := Trim(eOllamaURL.Text);
   Selected        := cbOllamaModel.Text;
   cbOllamaModel.Items.Clear;
   cbOllamaModel.Text       := Selected;
   lHelp.Caption            := Tr('Ollama: pobieranie listy modeli...');
   btnOllamaRefresh.Enabled := False;
   fModelsThread            := TOllamaModelsThread.Create(fModelsURL);
   fModelsThread.Start;
   ModelsTimer.Enabled := True;
  End;

 Procedure TfrmSettings.ModelsTick(Sender : TObject);
  Var
   Selected : String;
   Index    : Integer;
  Begin
   If (fModelsThread = Nil) Or (WaitForSingleObject(fModelsThread.Handle, 0) <> WAIT_OBJECT_0) Then
    Exit;
   ModelsTimer.Enabled      := False;
   btnOllamaRefresh.Enabled := True;
   Try
    If Not fRefreshPending And (fModelsURL = Trim(eOllamaURL.Text)) Then
     If fModelsThread.Error <> '' Then
      lHelp.Caption := Tr('Ollama: ') + Copy(fModelsThread.Error, 1, 75)
     Else
      Begin
       Selected := cbOllamaModel.Text;
       cbOllamaModel.Items.Assign(fModelsThread.Models);
       Index := cbOllamaModel.Items.IndexOf(Selected);
       If (Selected = '') And (cbOllamaModel.Items.Count > 0) Then
        Index                  := 0;
       cbOllamaModel.ItemIndex := Index;
       If (Index < 0) And (Selected <> '') Then
        cbOllamaModel.Text := Selected;
       If cbOllamaModel.Items.Count = 0 Then
        lHelp.Caption := Tr('Ollama: brak zainstalowanych modeli.')
       Else If (Index < 0) And (Selected <> '') Then
        lHelp.Caption := Tr('Ollama: zapisany model nie wystepuje na liscie serwera.')
       Else
        lHelp.Caption := Tr('Ollama: dostepne modele: ') + IntToStr(cbOllamaModel.Items.Count) + '.';
      End
    Else
     lHelp.Caption := Tr('Ollama: adres zmieniony; odswiez liste modeli.');
   Finally
    FreeAndNil(fModelsThread);
   End;
   If fRefreshPending Then
    RefreshOllamaModels(Self);
  End;

 Procedure ReadAnalysisWindow(Config : TMemIniFile; Landing : Boolean; Out BeforeSeconds, AfterSeconds : Integer);
  Var
   Prefix        : String;
   DefaultBefore : Integer;
  Begin
   Prefix        := 'takeoff_';
   DefaultBefore := 60;
   If Landing Then
    Begin
     Prefix        := 'landing_';
     DefaultBefore := 180;
    End;
   BeforeSeconds := EnsureRange(Config.ReadInteger('ai', Prefix + 'before_seconds', Config.ReadInteger('ai', 'context_before_seconds', DefaultBefore)), 1, 300);
   AfterSeconds  := EnsureRange(Config.ReadInteger('ai', Prefix + 'after_seconds', Config.ReadInteger('ai', 'context_after_seconds', 30)), 1, 300);
  End;

 Procedure TfrmSettings.Load(Config : TMemIniFile);
  Var
   BeforeSeconds : Integer;
   AfterSeconds  : Integer;
   i             : Integer;
   Row           : Integer;
   Source        : String;
   Target        : String;
  Begin
   fUpdateRequested               := False;
   cbInstrumentOverride.ItemIndex := EnsureRange(Config.ReadInteger('debug', 'instrument_kind', -1) + 1, 0, 6);
   cbB38MInfoLeft.Checked         := Config.ReadBool('instruments', 'b38m_flight_info_left', True);
   cbB38MInfo.Checked             := Config.ReadBool('instruments', 'b38m_flight_info', True);
   cbB38MAoA.Checked              := Config.ReadBool('instruments', 'b38m_aoa', False);
   cbB38MFD.Checked               := Config.ReadBool('instruments', 'b38m_flight_director', True);
   seGhostHz.Value                := EnsureRange(Config.ReadInteger('ghost', 'refresh_hz', 30), 5, 60);
   eGhostVMR.Text                 := Config.ReadString('ghost', 'vmr_file', '');
   cbAutomaticUpdates.Checked     := False;
   cbAutomaticUpdates.Enabled     := False;
   btnCheckUpdates.Enabled        := False;
   UnitsEditor.Strings.Clear;
   For i := 0 To DisplayUnitCount - 1 Do
    Begin
     Source                                            := SourceDisplayUnit(i);
     Target                                            := Config.ReadString('display_units', Source, Source);
     Row                                               := UnitsEditor.InsertRow(Source, Target, True);
     UnitsEditor.ItemProps[Row - 1].EditStyle          := esPickList;
     UnitsEditor.ItemProps[Row - 1].ReadOnly           := False;
     UnitsEditor.ItemProps[Row - 1].PickList.CommaText := DisplayUnitOptions(Source);
    End;
   cbLanguage.ItemIndex := 0;
   If Not SameText(Config.ReadString('ui', 'language', 'auto'), 'auto') Then
    For i := 0 To UILanguageCount - 1 Do
     If UILanguageLocales[i] = NormalizeLanguage(Config.ReadString('ui', 'language', 'auto')) Then
      Begin
       cbLanguage.ItemIndex := i + 1;
       Break;
      End;
   ReadAnalysisWindow(Config, False, BeforeSeconds, AfterSeconds);
   seBefore.Value := BeforeSeconds;
   seAfter.Value  := AfterSeconds;
   ReadAnalysisWindow(Config, True, BeforeSeconds, AfterSeconds);
   seLandingBefore.Value := BeforeSeconds;
   seLandingAfter.Value  := AfterSeconds;
   cbProvider.ItemIndex  := 0;
   If SameText(Config.ReadString('ai', 'provider', 'codex'), 'gemini') Then
    cbProvider.ItemIndex := 1;
   If SameText(Config.ReadString('ai', 'provider', 'codex'), 'ollama') Then
    cbProvider.ItemIndex         := 2;
   seOllamaContext.Value         := EnsureRange(Config.ReadInteger('ai', 'ollama_context_tokens', 32768), 2048, 262144);
   eOllamaURL.Text               := Config.ReadString('ai', 'ollama_url', 'http://localhost:11434');
   cbOllamaModel.Text            := Config.ReadString('ai', 'ollama_model', '');
   eCodexPath.Text               := Config.ReadString('ai', 'codex_path', '');
   eCodexModel.Text              := Config.ReadString('ai', 'codex_model', '');
   eGeminiModel.Text             := Config.ReadString('ai', 'model', 'gemma-4-31b-it');
   eGeminiKey.Text               := Config.ReadString('ai', 'gemini_api_key', '');
   seTimeout.Value               := EnsureRange(Config.ReadInteger('ai', 'timeout_seconds', 180), 1, 1800);
   ProviderPages.ActivePageIndex := cbProvider.ItemIndex;
  End;

 Procedure TfrmSettings.Save(Config : TMemIniFile);
  Var
   i : Integer;
  Begin
   Config.WriteBool('instruments', 'b38m_flight_info_left', cbB38MInfoLeft.Checked);
   Config.WriteBool('instruments', 'b38m_flight_info', cbB38MInfo.Checked);
   Config.WriteBool('instruments', 'b38m_aoa', cbB38MAoA.Checked);
   Config.WriteBool('instruments', 'b38m_flight_director', cbB38MFD.Checked);
   Config.WriteInteger('debug', 'instrument_kind', cbInstrumentOverride.ItemIndex - 1);
   Config.WriteInteger('ghost', 'refresh_hz', seGhostHz.Value);
   Config.WriteString('ghost', 'vmr_file', Trim(eGhostVMR.Text));
   Config.WriteBool('updates', 'automatic', False);
   For i := 1 To UnitsEditor.RowCount - 1 Do
    SaveDisplayUnit(Config, UnitsEditor.Cells[0, i], UnitsEditor.Cells[1, i]);
   LoadDisplayUnits(Config);
   If cbProvider.ItemIndex = 2 Then
    Config.WriteString('ai', 'provider', 'ollama')
   Else If cbProvider.ItemIndex = 1 Then
    Config.WriteString('ai', 'provider', 'gemini')
   Else
    Config.WriteString('ai', 'provider', 'codex');
   Config.WriteInteger('ai', 'ollama_context_tokens', seOllamaContext.Value);
   Config.WriteString('ai', 'ollama_url', Trim(eOllamaURL.Text));
   Config.WriteString('ai', 'ollama_model', Trim(cbOllamaModel.Text));
   Config.WriteString('ai', 'codex_path', Trim(eCodexPath.Text));
   Config.WriteString('ai', 'codex_model', Trim(eCodexModel.Text));
   Config.WriteString('ai', 'model', Trim(eGeminiModel.Text));
   Config.WriteString('ai', 'gemini_api_key', Trim(eGeminiKey.Text));
   Config.WriteInteger('ai', 'timeout_seconds', seTimeout.Value);
   Config.WriteInteger('ai', 'takeoff_before_seconds', seBefore.Value);
   Config.WriteInteger('ai', 'takeoff_after_seconds', seAfter.Value);
   Config.WriteInteger('ai', 'landing_before_seconds', seLandingBefore.Value);
   Config.WriteInteger('ai', 'landing_after_seconds', seLandingAfter.Value);
   If (cbLanguage.ItemIndex > 0) And (cbLanguage.ItemIndex <= UILanguageCount) Then
    Config.WriteString('ui', 'language', UILanguageLocales[cbLanguage.ItemIndex - 1])
   Else
    Config.WriteString('ui', 'language', 'auto');
   Config.UpdateFile;
   SetLanguage(Config.ReadString('ui', 'language', 'auto'));
  End;

End.
