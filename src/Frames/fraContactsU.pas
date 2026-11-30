/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraContacts"/> prezentującą kontakty
/// przyziemienia i kołowania (touchdowns/contacts) w siatce danych.
/// </summary>
Unit fraContactsU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions, Vcl.Grids,
  Vcl.DBGrids, Vcl.CheckLst, LocalizationU, Data.DB;

 Type
  /// <summary>
  /// Ramka VCL wyświetlająca tabelę kontaktów podwozia z podłożem w kontrolce
  /// <see cref="ContactGrid"/> oraz pasek narzędzi z akcją odpięcia okna.
  /// </summary>
  /// <remarks>
  /// Jednorazowo lokalizuje swoje kontrolki przy pierwszym przypisaniu kontrolki
  /// nadrzędnej w <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraContacts = Class(TFrame)
    WindowToolbar : TToolBar;
    WindowButton  : TToolButton;
    WindowActions : TActionList;
    aWindow       : TAction;
    ContactGrid   : TDBGrid;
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

 Procedure TfraContacts.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
