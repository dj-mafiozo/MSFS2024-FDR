{$StackFrames On}
/// <summary>
/// Jednostka okna dialogowego przypisywania nagrania lotu do grupy.
/// </summary>
Unit frmAssignGroupU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, LocalizationU, i18nLocalizer,
  i18nCore;

 Type
  /// <summary>
  /// Modalne okno dialogowe umożliwiające wybór lub wpisanie nazwy grupy dla nagrania lotu.
  /// </summary>
  /// <remarks>
  /// Formularz udostępnia listę rozwijaną <c>cbGroups</c> wypełnianą przez wywołującego przed wywołaniem
  /// <c>ShowModal</c> oraz standardowe przyciski zatwierdzenia i anulowania. Dziedziczy po
  /// <see cref="TLocalizedForm"/> w celu obsługi tłumaczeń interfejsu.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmAssignGroup = Class(TLocalizedForm)
   GroupAssignGroupBox : TGroupBox;
   cbGroups            : TComboBox;
   btnOK               : TButton;
   btnCancel           : TButton;
   AppTranslator       : TTranslator;
  End;

Implementation

{$R *.dfm}

End.
