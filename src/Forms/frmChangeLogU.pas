{$StackFrames On}
/// <summary>
/// Jednostka okna prezentującego historię zmian aplikacji w formacie Markdown.
/// </summary>
Unit frmChangeLogU;

Interface

 Uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

 Type
  /// <summary>
  /// Okno dialogowe wyświetlające sformatowaną historię zmian z pliku <c>changelog.md</c> lub <c>CHANGELOG.en.md</c>.
  /// </summary>
  /// <remarks>
  /// Dobór pliku i etykiet zależy od bieżącego języka aplikacji (<c>LocalizationU.Language</c>).
  /// Plik wyszukiwany jest w katalogu aplikacji oraz w katalogu nadrzędnym, a jego treść renderowana jest
  /// w kontrolce <c>Content</c> za pomocą <see cref="MarkdownRichEditU.RenderMarkdown"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmChangeLog = Class(TForm)
   Content  : TRichEdit;
   Buttons  : TPanel;
   btnClose : TButton;
   /// <summary>
   /// Wczytuje odpowiednią wersję językową pliku historii zmian i renderuje ją w kontrolce <c>Content</c>.
   /// </summary>
   /// <param name="Sender">Formularz wywołujący zdarzenie <c>OnShow</c>.</param>
   /// <remarks>
   /// Jeśli plik nie istnieje w katalogu aplikacji ani w katalogu nadrzędnym, w kontrolce wyświetlany jest
   /// komunikat o niedostępności pliku.
   /// </remarks>
   Procedure FormShow(Sender : TObject);
  End;

/// <summary>
/// Tworzy, wyświetla modalnie i zwalnia okno historii zmian aplikacji.
/// </summary>
/// <param name="Owner">Komponent będący właścicielem okna dialogowego; może być <c>nil</c>.</param>
/// <seealso cref="TfrmChangeLog"/>

 Procedure ShowChangeLog(Owner : TComponent);

Implementation

 Uses
  System.SysUtils, System.IOUtils, LocalizationU, AppPathsU, MarkdownRichEditU;
{$R *.dfm}

 Procedure TfrmChangeLog.FormShow(Sender : TObject);
  Var
   Name : String;
   Path : String;
  Begin
   If SameText(Copy(Language, 1, 2), 'pl') Then
    Begin
     Name             := 'changelog.md';
     Caption          := 'Historia zmian';
     btnClose.Caption := 'Zamknij';
    End
   Else
    Begin
     Name             := 'CHANGELOG.en.md';
     Caption          := 'Changelog';
     btnClose.Caption := 'Close';
    End;
   Path := TPath.Combine(ApplicationDirectory, Name);
   If Not FileExists(Path) Then
    Path := TPath.GetFullPath(TPath.Combine(ApplicationDirectory, '..\' + Name));
   If FileExists(Path) Then
    RenderMarkdown(Content, TFile.ReadAllText(Path, TEncoding.UTF8))
   Else
    Content.Text := Name + ' — file unavailable';
  End;

 Procedure ShowChangeLog(Owner : TComponent);
  Var
   f : TfrmChangeLog;
  Begin
   f := TfrmChangeLog.Create(Owner);
   Try
    f.ShowModal;
   Finally
    f.Free;
   End;
  End;

End.
