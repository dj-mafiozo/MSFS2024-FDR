/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraEvents"/> prezentującą zarejestrowane
/// zdarzenia lotu w siatce danych.
/// </summary>
Unit fraEventsU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions, Vcl.Grids,
  Vcl.DBGrids, Vcl.CheckLst, LocalizationU, Data.DB;

 Type
  /// <summary>
  /// Ramka VCL wyświetlająca tabelę zdarzeń lotu w kontrolce <see cref="EventGrid"/>
  /// wraz z paskiem narzędzi do odpinania widoku do osobnego okna.
  /// </summary>
  /// <remarks>
  /// Jednorazowo lokalizuje swoje kontrolki przy pierwszym przypisaniu kontrolki
  /// nadrzędnej w <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraEvents = Class(TFrame)
    WindowToolbar : TToolBar;
    WindowButton  : TToolButton;
    WindowActions : TActionList;
    aWindow       : TAction;
    EventGrid     : TDBGrid;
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

 Procedure TfraEvents.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
