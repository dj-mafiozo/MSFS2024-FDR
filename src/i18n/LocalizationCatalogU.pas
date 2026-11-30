{$StackFrames On}
/// <summary>Ładowanie katalogu tłumaczeń <c>MSFS2024-FDR.i18n</c> z zasobów wbudowanych lub z dysku.</summary>
Unit LocalizationCatalogU;

Interface

 Uses
  i18nLocalizer;

 Type
  /// <summary>Rozszerzenie klasy <c>TLocalizer</c> udostępniające publicznie właściwość <c>Catalog</c>.</summary>
  TApplicationLocalizer = Class(TLocalizer)
   Public
    /// <summary>Katalog tłumaczeń załadowany do lokalizatora aplikacji.</summary>
    Property Catalog;
  End;

/// <summary>Zwraca ścieżkę do pliku katalogu tłumaczeń <c>MSFS2024-FDR.i18n</c>.</summary>
/// <returns>Bezwzględna ścieżka do pliku katalogu obok EXE lub w katalogu <c>..\Translations</c>.</returns>

 Function ApplicationCatalogFile : String;
 /// <summary>Ładuje katalog tłumaczeń do wskazanego lokalizatora z zasobu <c>SETUP_I18N</c> lub z pliku na dysku.</summary>
 /// <param name="Localizer">Docelowa instancja lokalizatora aplikacji.</param>
 /// <remarks>Tymczasowo inicjalizuje COM (STA) na potrzeby parsera XML używanego przez bibliotekę i18n.</remarks>
 Procedure LoadApplicationCatalog(Localizer : TApplicationLocalizer);

Implementation

 Uses
  System.Classes, System.SysUtils, System.IOUtils, Winapi.ActiveX, Winapi.Windows;

 Function ApplicationCatalogFile : String;
  Const
   FileName = 'MSFS2024-FDR.i18n';
  Var
   Base : String;
  Begin
   Base   := ExtractFilePath(ParamStr(0));
   Result := TPath.Combine(Base, FileName);
   // Development/test binaries can read the same authoritative source catalog.
   If Not TFile.Exists(Result) Then
    Result := TPath.GetFullPath(TPath.Combine(Base, '..\Translations\' + FileName));
  End;

 Procedure LoadApplicationCatalog(Localizer : TApplicationLocalizer);
  Var
   InitResult : HRESULT;
   Embedded   : TResourceStream;
  Begin
   InitResult := CoInitializeEx(Nil, COINIT_APARTMENTTHREADED);
   Try
    If FindResource(HInstance, 'SETUP_I18N', RT_RCDATA) <> 0 Then
     Begin
      Embedded := TResourceStream.Create(HInstance, 'SETUP_I18N', RT_RCDATA);
      Try
       Localizer.Catalog.LoadFromStream(Embedded);
      Finally
       Embedded.Free;
      End;
     End
    Else
     Localizer.Catalog.LoadFromFile(ApplicationCatalogFile);
   Finally
    If (InitResult = S_OK) Or (InitResult = S_FALSE) Then
     CoUninitialize;
   End;
  End;

End.
