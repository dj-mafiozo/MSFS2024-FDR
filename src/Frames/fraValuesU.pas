{$StackFrames On}
/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraValues"/> do wyświetlania
/// i filtrowania bieżących wartości parametrów telemetrycznych.
/// </summary>
Unit fraValuesU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions, Vcl.Grids,
  LocalizationU;

 Type
  /// <summary>
  /// Ramka VCL prezentująca tabelę wartości telemetrii <see cref="DataGrid"/>
  /// z polem wyszukiwania <see cref="eValueSearch"/> oraz możliwością odpięcia do osobnego okna.
  /// </summary>
  /// <remarks>
  /// Jednorazowo lokalizuje swoje kontrolki przy pierwszym przypisaniu kontrolki
  /// nadrzędnej w <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraValues = Class(TFrame)
    WindowToolbar : TToolBar;
    WindowButton  : TToolButton;
    WindowActions : TActionList;
    aWindow       : TAction;
    DataGrid      : TStringGrid;
    eValueSearch  : TEdit;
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

 Procedure TfraValues.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
