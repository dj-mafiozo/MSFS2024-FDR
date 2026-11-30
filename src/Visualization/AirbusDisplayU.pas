/// <summary>
/// Definiuje abstrakcyjną kontrolkę bazową wyświetlaczy kokpitowych Airbus (640x640)
/// z buforowaniem w bitmapie i prymitywami rysowania.
/// </summary>
Unit AirbusDisplayU;

Interface

 Uses
  System.Classes, System.Types, Vcl.Controls, Vcl.Graphics, FlightDatabaseU, AirbusDataU;

 Type
  /// <summary>
  /// Bazowa kontrolka VCL dla wyświetlaczy Airbus (PFD, E/WD, SD), renderująca obraz
  /// w wirtualnej rozdzielczości 640x640 z zachowaniem proporcji.
  /// </summary>
  /// <remarks>
  /// Klasy potomne implementują metodę abstrakcyjną <see cref="Render"/>, korzystając z bufora
  /// <c>fBuffer</c>, adaptera <see cref="Data"/> oraz chronionych metod rysujących.
  /// </remarks>
  /// <permission cref="Vcl.Controls.TCustomControl">Wszystkie operacje rysowania i odświeżania muszą odbywać się w wątku głównym VCL.</permission>
  TAirbusDisplay = Class(TCustomControl)
   Protected
    /// <summary>Wewnętrzny bufor bitmapowy 32-bitowy o bazowym rozmiarze 640x640.</summary>
    fBuffer : TBitmap;
    /// <summary>Adapter dostępu do bieżących danych telemetrycznych Airbus.</summary>
    fData : TAirbusData;
    /// <summary>
    /// Renderuje zawartość konkretnego wyświetlacza na buforze <c>fBuffer</c>.
    /// </summary>
    Procedure Render; Virtual; Abstract;
    /// <summary>
    /// Przerysowuje kontrolkę, wywołując <see cref="Render"/> w przeskalowanym buforze i kopiując wynik na ekran.
    /// </summary>
    Procedure Paint; Override;
    /// <summary>
    /// Rysuje tekst czcionką <c>Consolas</c> w układzie współrzędnych bufora.
    /// </summary>
    /// <param name="x">Współrzędna pozioma lewego brzegu tekstu.</param>
    /// <param name="y">Współrzędna pionowa górnego brzegu tekstu.</param>
    /// <param name="s">Treść napisu do narysowania.</param>
    /// <param name="Col">Kolor czcionki (domyślnie <c>clWhite</c>).</param>
    /// <param name="Size">Rozmiar czcionki w punktach (domyślnie 16).</param>
    Procedure Text(x, y : Integer; Const s : String; Col : TColor = clWhite; Size : Integer = 16);
    /// <summary>
    /// Rysuje odcinek między dwoma punktami na buforze wyświetlacza.
    /// </summary>
    /// <param name="X1">Współrzędna X punktu początkowego.</param>
    /// <param name="Y1">Współrzędna Y punktu początkowego.</param>
    /// <param name="X2">Współrzędna X punktu końcowego.</param>
    /// <param name="Y2">Współrzędna Y punktu końcowego.</param>
    /// <param name="Col">Kolor linii (domyślnie <c>clWhite</c>).</param>
    /// <param name="w">Grubość linii w pikselach (domyślnie 1).</param>
    Procedure Line(X1, Y1, X2, Y2 : Integer; Col : TColor = clWhite; w : Integer = 1);
    /// <summary>
    /// Rysuje niewypełniony prostokąt (ramkę) o grubości 1 px na buforze wyświetlacza.
    /// </summary>
    /// <param name="X1">Współrzędna X lewego górnego narożnika.</param>
    /// <param name="Y1">Współrzędna Y lewego górnego narożnika.</param>
    /// <param name="X2">Współrzędna X prawego dolnego narożnika.</param>
    /// <param name="Y2">Współrzędna Y prawego dolnego narożnika.</param>
    /// <param name="Col">Kolor obramowania (domyślnie <c>clWhite</c>).</param>
    Procedure Box(X1, Y1, X2, Y2 : Integer; Col : TColor = clWhite);
    /// <summary>
    /// Rysuje sformatowaną wartość liczbową lub symbol <c>--</c>, gdy wartość jest nieprawidłowa.
    /// </summary>
    /// <param name="x">Współrzędna X tekstu.</param>
    /// <param name="y">Współrzędna Y tekstu.</param>
    /// <param name="v">Wartość liczbowa do wyświetlenia.</param>
    /// <param name="Digits">Liczba cyfr po przecinku (domyślnie 0).</param>
    /// <param name="Col">Kolor tekstu dla poprawnej wartości (domyślnie <c>clLime</c>).</param>
    Procedure Number(x, y : Integer; v : Double; Digits : Integer = 0; Col : TColor = clLime);
    /// <summary>
    /// Rysuje półokrągły wskaźnik wskazówkowy z podziałką, odczytem cyfrowym i etykietą.
    /// </summary>
    /// <param name="x">Współrzędna X środka łuku.</param>
    /// <param name="y">Współrzędna Y środka łuku.</param>
    /// <param name="r">Promień łuku w pikselach.</param>
    /// <param name="v">Bieżąca wartość parametru.</param>
    /// <param name="Maximum">Wartość maksymalna odpowiadająca końcowi skali.</param>
    /// <param name="LabelText">Etykieta opisowa wyświetlana pod wskaźnikiem.</param>
    Procedure Gauge(x, y, r : Integer; v, Maximum : Double; Const LabelText : String);
   Public
    /// <summary>
    /// Tworzy wyświetlacz Airbus, konfiguruje podwójne buforowanie i alokuje bufor oraz adapter danych.
    /// </summary>
    /// <param name="AOwner">Właściciel komponentu VCL.</param>
    Constructor Create(AOwner : TComponent); Override;
    /// <summary>
    /// Zwalnia adapter danych oraz bufor bitmapowy.
    /// </summary>
    Destructor  Destroy; Override;
    /// <summary>
    /// Aktualizuje wyświetlany punkt lotu i zleca przerysowanie kontrolki.
    /// </summary>
    /// <param name="Plot">Wykres lotu z telemetrią.</param>
    /// <param name="Index">Indeks próbki w <paramref name="Plot"/>.</param>
    Procedure   SetPoint(Plot : TTripPlot; Index : Integer); Virtual;
    /// <summary>
    /// Czyści dane wyświetlacza i odświeża widok.
    /// </summary>
    Procedure   Clear; Virtual;
    /// <summary>
    /// Zwraca wewnętrzny adapter danych telemetrycznych Airbus.
    /// </summary>
    /// <value>Instancja <see cref="TAirbusData"/> powiązana z wyświetlaczem.</value>
    Property Data : TAirbusData Read fData;
  End;

Implementation

 Uses
  InstrumentRenderU, Winapi.Windows, System.SysUtils, System.Math, InstrumentDataU;

 Constructor TAirbusDisplay.Create(AOwner : TComponent);
  Begin
   Inherited;
   DoubleBuffered      := True;
   ParentBiDiMode      := False;
   BiDiMode            := bdLeftToRight;
   fBuffer             := Vcl.Graphics.TBitmap.Create;
   fBuffer.PixelFormat := pf32bit;
   fBuffer.SetSize(640, 640);
   fData := TAirbusData.Create;
  End;

 Destructor TAirbusDisplay.Destroy;
  Begin
   fData.Free;
   fBuffer.Free;
   Inherited;
  End;

 Procedure TAirbusDisplay.SetPoint(Plot : TTripPlot; Index : Integer);
  Begin
   fData.SetPoint(Plot, Index);
   Invalidate;
  End;

 Procedure TAirbusDisplay.Clear;
  Begin
   fData.Clear;
   Invalidate;
  End;

 Procedure TAirbusDisplay.Text(x, y : Integer; Const s : String; Col : TColor; Size : Integer);
  Begin
   With fBuffer.Canvas Do
    Begin
     Font.Name   := 'Consolas';
     Font.Size   := Size;
     Font.Style  := [];
     Font.Color  := Col;
     Brush.Style := bsClear;
     TextOut(x, y, s);
    End;
  End;

 Procedure TAirbusDisplay.Number(x, y : Integer; v : Double; Digits : Integer; Col : TColor);
  Begin
   If InstrumentValid(v) Then
    Text(x, y, Format('%.*f', [Digits, v], TFormatSettings.Create('en-US')), Col)
   Else
    Text(x, y, '--', clSilver);
  End;

 Procedure TAirbusDisplay.Line(X1, Y1, X2, Y2 : Integer; Col : TColor; w : Integer);
  Begin
   With fBuffer.Canvas Do
    Begin
     Pen.Color := Col;
     Pen.Width := w;
     MoveTo(X1, Y1);
     LineTo(X2, Y2);
    End;
  End;

 Procedure TAirbusDisplay.Box(X1, Y1, X2, Y2 : Integer; Col : TColor);
  Begin
   With fBuffer.Canvas Do
    Begin
     Brush.Style := bsClear;
     Pen.Color   := Col;
     Pen.Width   := 1;
     Rectangle(X1, Y1, X2, Y2);
    End;
  End;

 Procedure TAirbusDisplay.Gauge(x, y, r : Integer; v, Maximum : Double; Const LabelText : String);
  Var
   i  : Integer;
   a  : Double;
   P1 : TPoint;
   P2 : TPoint;
  Begin
   With fBuffer.Canvas Do
    Begin
     Brush.Style := bsClear;
     Pen.Width   := 2;
     Pen.Color   := clWhite;
     Arc(x - r, y - r, x + r, y + r, x + r, y, x - r, y);
    End;
   For i := 0 To 4 Do
    Begin
     a  := Pi - i * Pi / 4;
     P1 := Point(x + Round(Cos(a) * r), y - Round(Sin(a) * r));
     P2 := Point(x + Round(Cos(a) * (r - 8)), y - Round(Sin(a) * (r - 8)));
     Line(P1.x, P1.y, P2.x, P2.y);
    End;
   If InstrumentValid(v) Then
    Begin
     a := Pi - EnsureRange(v / Maximum, 0.0, 1.0) * Pi;
     Line(x, y, x + Round(Cos(a) * (r - 6)), y - Round(Sin(a) * (r - 6)), clLime, 3);
    End;
   Number(x - 30, y + 3, v, 1);
   Text(x - r, y + 33, LabelText, clWhite, 11);
  End;

 Procedure TAirbusDisplay.Paint;
  Var
   Scale    : Double;
   w        : Integer;
   h        : Integer;
   RenderDC : Integer;
   Target   : TRect;
  Begin
   Canvas.Brush.Style := bsSolid;
   Canvas.Brush.Color := clBlack;
   Canvas.FillRect(ClientRect);
   If (ClientWidth < 1) Or (ClientHeight < 1) Then
    Exit;
   RenderDC := BeginInstrumentRender(fBuffer, 640, 640, ClientWidth, ClientHeight);
   Try
    fBuffer.Canvas.Brush.Style := bsSolid;
    fBuffer.Canvas.Brush.Color := clBlack;
    fBuffer.Canvas.FillRect(Rect(0, 0, 640, 640));
    Render;
   Finally
    EndInstrumentRender(fBuffer, RenderDC);
   End;
   Scale  := Min(ClientWidth / 640, ClientHeight / 640);
   w      := Max(1, Round(640 * Scale));
   h      := Max(1, Round(640 * Scale));
   Target := Rect((ClientWidth - w) Div 2, (ClientHeight - h) Div 2, (ClientWidth + w) Div 2, (ClientHeight + h) Div 2);
   DrawInstrumentBitmap(Canvas, Target, fBuffer);
  End;

End.
