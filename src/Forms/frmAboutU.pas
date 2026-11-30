{$StackFrames On}
/// <summary>
/// Jednostka okna dialogowego „O programie” aplikacji MSFS2024-FDR.
/// </summary>
/// <remarks>
/// Zawiera formularz <see cref="TfrmAbout"/> prezentujący wersję pliku, informacje o prawach autorskich,
/// licencji, odnośnik do projektu źródłowego oraz dostęp do pomocy aplikacji.
/// </remarks>
Unit frmAboutU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, LocalizationU, i18nLocalizer,
  i18nCore;

 Type
  /// <summary>
  /// Okno dialogowe wyświetlające informacje o aplikacji, jej wersji, autorstwie i licencji.
  /// </summary>
  /// <remarks>
  /// Dziedziczy po <see cref="TLocalizedForm"/>, dzięki czemu automatycznie reaguje na zmianę języka
  /// interfejsu i odświeża etykietę wersji na podstawie zasobów <c>VersionInfo</c>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmAbout = Class(TLocalizedForm)
    lName         : TLabel;
    lVersion      : TLabel;
    lCopyright    : TLabel;
    lTechnology   : TLabel;
    lDescription  : TLabel;
    lAttribution  : TLabel;
    lLicense      : TLabel;
    btnUpstream   : TButton;
    btnHelp       : TButton;
    btnClose      : TButton;
    AppTranslator : TTranslator;
    /// <summary>
    /// Odświeża etykiety wersji, praw autorskich i nazwy produktu na podstawie bieżących metadanych pliku wykonywalnego.
    /// </summary>
    /// <param name="Sender">Obiekt wywołujący zdarzenie (np. formularz lub komponent tłumaczenia).</param>
    /// <remarks>
    /// Gdy <c>VersionInfo.Available</c> ma wartość <c>False</c>, etykiety <c>lVersion</c> i <c>lCopyright</c>
    /// są czyszczone.
    /// </remarks>
    Procedure RefreshVersion(Sender : TObject);
    /// <summary>
    /// Otwiera w domyślnej przeglądarce stronę projektu źródłowego w serwisie GitHub.
    /// </summary>
    /// <param name="Sender">Przycisk wywołujący akcję.</param>
    Procedure ProjectClick(Sender : TObject);
    /// <summary>
    /// Otwiera kontekstową pomoc aplikacji dla okna „O programie”.
    /// </summary>
    /// <param name="Sender">Przycisk pomocy wywołujący akcję.</param>
    /// <seealso cref="AppHelpU.ShowAppHelp"/>
    Procedure HelpClick(Sender : TObject);
   Public
    /// <summary>
    /// Tworzy instancję okna „O programie” i inicjalizuje wyświetlane informacje o wersji.
    /// </summary>
    /// <param name="AOwner">Komponent będący właścicielem formularza; może być <c>nil</c>.</param>
    Constructor Create(AOwner : TComponent); Override;
  End;

Implementation

 Uses
  Winapi.Windows, Winapi.ShellAPI, AppHelpU, VersionU, System.SysUtils;

{$R *.dfm}

 Constructor TfrmAbout.Create(AOwner : TComponent);
  Begin
   Inherited;
   RefreshVersion(Self);
  End;

 Procedure TfrmAbout.RefreshVersion(Sender : TObject);
  Begin
   If Not VersionInfo.Available Then
    Begin
     lVersion.Caption   := '';
     lCopyright.Caption := '';
     Exit;
    End;
   lVersion.Caption   := Tr('Wersja') + ' ' + VersionInfo.FileVersion;
   lCopyright.Caption := VersionInfo.LegalCopyright;
   If VersionInfo.ProductName <> '' Then
    lDescription.Caption := VersionInfo.ProductName;
  End;

 Procedure TfrmAbout.ProjectClick(Sender : TObject);
  Begin
   ShellExecute(Handle, 'open', 'https://github.com/MichaelHsu170/MSFS-Flight-Data-Recorder', Nil, Nil, SW_SHOWNORMAL);
  End;

 Procedure TfrmAbout.HelpClick(Sender : TObject);
  Begin
   ShowAppHelp(Self);
  End;

End.
