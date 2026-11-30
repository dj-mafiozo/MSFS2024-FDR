/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraGSX"/> prezentującą stan i postęp
/// usług naziemnych GSX (boarding, deboarding, tankowanie, catering, odladzanie, wypychanie).
/// </summary>
Unit fraGSXU;

Interface

 Uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.ToolWin, Vcl.ActnList, System.Actions, Vcl.Grids,
  Vcl.DBGrids, Vcl.CheckLst, LocalizationU;

 Type
  /// <summary>
  /// Ramka VCL wyświetlająca paski postępu poszczególnych usług naziemnych GSX
  /// oraz szczegółową tabelę zmiennych w <see cref="GSXGrid"/>.
  /// </summary>
  /// <remarks>
  /// Zawiera dedykowane panele postępu dla boardingu (pasażerowie i cargo),
  /// deboardingu, tankowania, cateringu, wypychania (departure) oraz odladzania (deice).
  /// Jednorazowo lokalizuje swoje kontrolki przy pierwszym osadzeniu w <see cref="SetParent"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraGSX = Class(TFrame)
    WindowToolbar              : TToolBar;
    WindowButton               : TToolButton;
    WindowActions              : TActionList;
    aWindow                    : TAction;
    GSXProgressPanel           : TPanel;
    GSXBoardingProgressPanel   : TPanel;
    GSXBoardingProgressLabel   : TLabel;
    GSXBoardingProgress        : TProgressBar;
    GSXBoardingCargoProgress   : TProgressBar;
    GSXDeboardingProgressPanel : TPanel;
    GSXDeboardingProgressLabel : TLabel;
    GSXDeboardingProgress      : TProgressBar;
    GSXDeboardingCargoProgress : TProgressBar;
    GSXRefuelingProgressPanel  : TPanel;
    GSXRefuelingProgressLabel  : TLabel;
    GSXRefuelingProgress       : TProgressBar;
    GSXCateringProgressPanel   : TPanel;
    GSXCateringProgressLabel   : TLabel;
    GSXCateringProgress        : TProgressBar;
    GSXDepartureProgressPanel  : TPanel;
    GSXDepartureProgressLabel  : TLabel;
    GSXDepartureProgress       : TProgressBar;
    GSXDeiceProgressPanel      : TPanel;
    GSXDeiceProgressLabel      : TLabel;
    GSXDeiceProgress           : TProgressBar;
    GSXGrid                    : TStringGrid;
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

 Procedure TfraGSX.SetParent(AParent : TWinControl);
  Begin
   Inherited;
   If (AParent <> Nil) And Not fLocalized Then
    Begin
     LocalizeRoot(Self);
     fLocalized := True;
    End;
  End;

End.
