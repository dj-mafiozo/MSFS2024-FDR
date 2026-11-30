{$StackFrames On}
/// <summary>
/// Jednostka modalnego okna hostującego widok planu lotu SimBrief.
/// </summary>
Unit frmSimBriefU;

Interface

 Uses
  LocalizationU, i18nLocalizer, i18nCore, System.Classes, Vcl.Forms, Vcl.Controls,
  Vcl.ExtCtrls, Vcl.StdCtrls;

 Type
  /// <summary>
  /// Modalny formularz kontenerowy udostępniający panel <c>ViewHost</c> do tymczasowego osadzenia ramki SimBrief.
  /// </summary>
  /// <remarks>
  /// Dziedziczy po <see cref="TLocalizedForm"/>. Do otwierania okna z automatycznym przywracaniem poprzedniego
  /// rodzica kontrolki służy procedura <see cref="ShowSimBriefWindow"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TForm">Wymaga wywołania z głównego wątku VCL.</permission>
  TfrmSimBrief = Class(TLocalizedForm)
   AppTranslator : TTranslator;
   ViewGroupBox  : TGroupBox;
   ViewHost      : TPanel;
   btnClose      : TButton;
  End;

/// <summary>
/// Wyświetla przekazaną kontrolkę <paramref name="View"/> w modalnym oknie <see cref="TfrmSimBrief"/>,
/// a po zamknięciu przywraca jej poprzedniego rodzica oraz wyrównanie (<c>Align</c>).
/// </summary>
/// <param name="View">Kontrolka (np. ramka <c>TfraSimBrief</c>), która ma zostać tymczasowo przeniesiona do okna modalnego.</param>

 Procedure ShowSimBriefWindow(View : TWinControl);

Implementation

{$R *.dfm}

 Procedure ShowSimBriefWindow(View : TWinControl);
  Var
   Window         : TfrmSimBrief;
   PreviousParent : TWinControl;
   PreviousAlign  : TAlign;
  Begin
   PreviousParent := View.Parent;
   PreviousAlign  := View.Align;
   Window         := TfrmSimBrief.Create(GetParentForm(View));
   Try
    View.Parent := Window.ViewHost;
    View.Align  := alClient;
    Window.ShowModal;
   Finally
    View.Parent := PreviousParent;
    View.Align  := PreviousAlign;
    Window.Free;
   End;
  End;

End.
