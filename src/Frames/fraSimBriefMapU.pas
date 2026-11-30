/// <summary>
/// Jednostka zawierająca ramkę <see cref="TfraSimBriefMap"/> wyświetlającą pojedynczą
/// mapę pogodową lub trasową pobraną z pakietu SimBrief OFP.
/// </summary>
Unit fraSimBriefMapU;

Interface

 Uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, SimBriefMapsU;

 Type
  /// <summary>
  /// Ramka VCL prezentująca tytuł mapy, obraz GIF w <see cref="MapImage"/> lub komunikat
  /// błędu w <see cref="MapStatus"/>, automatycznie dopasowująca swoją wysokość do proporcji obrazu.
  /// </summary>
  /// <remarks>
  /// Przy zmianie szerokości ramki zdarzenie <see cref="FrameResize"/> przelicza docelową
  /// wysokość na podstawie oryginalnych wymiarów obrazu i powiadamia kontener przez <see cref="OnHeightChanged"/>.
  /// </remarks>
  /// <threadsafety static="false" instance="false"/>
  /// <permission cref="Vcl.Forms.TApplication">Wymaga wywołania w głównym wątku interfejsu VCL.</permission>
  TfraSimBriefMap = Class(TFrame)
    MapTitle  : TLabel;
    MapImage  : TImage;
    MapStatus : TLabel;
    /// <summary>
    /// Przelicza wysokość ramki z zachowaniem proporcji obrazu mapy i wywołuje <see cref="OnHeightChanged"/>.
    /// </summary>
    /// <param name="Sender">Obiekt zgłaszający zdarzenie zmiany rozmiaru.</param>
    Procedure FrameResize(Sender : TObject);
   Private
    fImageWidth  : Integer;
    fImageHeight : Integer;
    fSizing      : Boolean;
   Public
    /// <summary>
    /// Zdarzenie wywoływane po automatycznej zmianie wysokości ramki wynikającej ze skalowania mapy.
    /// </summary>
    /// <value>Uchwyt zdarzenia <c>TNotifyEvent</c> lub <c>nil</c>.</value>
    OnHeightChanged : TNotifyEvent;
    /// <summary>
    /// Wiąże dane mapy SimBrief z ramką, dekodując obraz GIF z bufora binarnego
    /// lub wyświetlając komunikat statusu/błędu.
    /// </summary>
    /// <param name="Map">Rekord <see cref="SimBriefMapsU.TSimBriefMap"/> zawierający nazwę, dane binarne obrazu oraz ewentualny błąd.</param>
    Procedure Bind(Const Map : TSimBriefMap);
  End;

Implementation

 Uses
  System.SysUtils, System.Math, Vcl.Imaging.GIFImg;
{$R *.dfm}

 Procedure TfraSimBriefMap.Bind(Const Map : TSimBriefMap);
  Var
   Stream : TBytesStream;
   GIF    : TGIFImage;
  Begin
   MapTitle.Caption  := Map.Name;
   MapStatus.Caption := Map.Error;
   MapImage.Picture.Assign(Nil);
   fImageWidth  := 0;
   fImageHeight := 0;
   If Length(Map.Data) > 0 Then
    Begin
     Stream := TBytesStream.Create(Map.Data);
     GIF    := TGIFImage.Create;
     Try
      Try
       GIF.LoadFromStream(Stream);
       GIF.Animate  := False;
       fImageWidth  := GIF.Width;
       fImageHeight := GIF.Height;
       MapImage.Picture.Assign(GIF);
      Except
       On E : Exception Do
        MapStatus.Caption := E.Message;
      End;
     Finally
      GIF.Free;
      Stream.Free;
     End;
    End;
   MapImage.Visible  := fImageWidth > 0;
   MapStatus.Visible := Not MapImage.Visible;
   FrameResize(Self);
  End;

 Procedure TfraSimBriefMap.FrameResize(Sender : TObject);
  Var
   h : Integer;
  Begin
   If fSizing Or (MapTitle = Nil) Or (MapImage = Nil) Then
    Exit;
   fSizing := True;
   Try
    h := 64;
    If fImageWidth > 0 Then
     h := MapTitle.Height + Max(1, Round(Max(1, ClientWidth) * fImageHeight / fImageWidth));
    If Height <> h Then
     Begin
      Height := h;
      If Assigned(OnHeightChanged) Then
       OnHeightChanged(Self);
     End;
   Finally
    fSizing := False;
   End;
  End;

End.
