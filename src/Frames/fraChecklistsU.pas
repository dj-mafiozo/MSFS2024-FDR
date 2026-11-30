{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraChecklists"/> do przeglądania
/// i odhaczania list kontrolnych lotu.
/// </summary>
Unit fraChecklistsU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions,
  Vcl.CheckLst, LocalizationU;

 Type
  /// <summary>
  /// Ramka VCL prezentująca listy kontrolne (checklists) z wyborem aktywnej listy
  /// w <see cref="ChecklistSelector"/> oraz pozycjami w <see cref="ChecklistItems"/>.
  /// </summary>
  /// <remarks>
  /// Gdy brak dostępnych list kontrolnych, widoczna jest etykieta <see cref="ChecklistEmpty"/>.
  /// Ramka obsługuje odpięcie do osobnego okna za pomocą akcji <see cref="aWindow"/>
  /// i jednorazowo lokalizuje swoje kontrolki w <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraChecklists = Class(TFrame)
    WindowToolbar     : TToolBar;
    WindowButton      : TToolButton;
    WindowActions     : TActionList;
    aWindow           : TAction;
    ChecklistSelector : TComboBox;
    ChecklistEmpty    : TLabel;
    ChecklistItems    : TCheckListBox;
   Private
    fLocalized : Boolean;
   Protected
    /// <summary>
    /// Przypisuje kontrolkę nadrzędną i jednorazowo lokalizuje etykiety ramki.
    /// </summary>
    /// <param name="AParent">Docelowa kontrolka nadrzędna lub <c>nil</c> przy odpinaniu ramki.</param>
    /// <remarks>
    /// Wywołuje <see cref="LocalizationU.LocalizeRoot"/> tylko przy pierwszym
    /// niezerowym przypisaniu <paramref name="AParent"/>.
    /// </remarks>
    Procedure SetParent(AParent : TWinControl); Override;
  End;

Implementation
{$R *.dfm}

 Procedure TfraChecklists.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
