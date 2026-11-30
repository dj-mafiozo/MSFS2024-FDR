/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraFlightPlan"/> do wyświetlania
/// tekstowego planu lotu.
/// </summary>
Unit fraFlightPlanU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions, Vcl.Grids,
  Vcl.DBGrids, Vcl.CheckLst, LocalizationU;

 Type
  /// <summary>
  /// Ramka VCL prezentująca treść planu lotu w polu tekstowym <see cref="mPlan"/>
  /// wraz z paskiem narzędzi umożliwiającym odpięcie widoku do osobnego okna.
  /// </summary>
  /// <remarks>
  /// Ramka automatycznie uruchamia jednorazową lokalizację swoich kontrolek
  /// w momencie pierwszego przypisania do kontrolki nadrzędnej przez <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraFlightPlan = Class(TFrame)
    WindowToolbar : TToolBar;
    WindowButton  : TToolButton;
    WindowActions : TActionList;
    aWindow       : TAction;
    mPlan         : TMemo;
    ToolBar5      : TToolBar;
    ToolButton7   : TToolButton;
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

 Procedure TfraFlightPlan.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
