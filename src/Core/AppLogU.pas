{$StackFrames On}
/// <summary>
///  Moduł dziennika diagnostycznego i automatycznego zapisu zrzutów awaryjnych (minidump).
/// </summary>
/// <remarks>
///  Zapewnia wątkowo bezpieczne dopisywanie komunikatów UTF-8 do pliku logu z filtrowaniem
///  według poziomu szczegółowości oraz rejestruje filtr nieobsłużonych wyjątków Windows
///  zapisujący plik <c>.dmp</c> przy użyciu <c>dbghelp.dll</c>.
/// </remarks>
/// <threadsafety static="true" instance="true"/>
Unit AppLogU;

Interface

 Uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs;

/// <summary>
///  Inicjalizuje plik dziennika, poziom logowania oraz obsługę zrzutów awaryjnych <c>.dmp</c>.
/// </summary>
/// <remarks>
///  Przy pierwszym wywołaniu ładuje bibliotekę <c>dbghelp.dll</c> i instaluje filtr
///  nieobsłużonych wyjątków (<c>SetUnhandledExceptionFilter</c>). Jeśli docelowy plik logu już
///  istnieje, przenosi go do pliku z sufiksem <c>.old</c>.
/// </remarks>
/// <param name="Path">Pełna ścieżka do pliku dziennika (plik zrzutu otrzyma rozszerzenie <c>.dmp</c>).</param>
/// <param name="Level">
///  Nazwa maksymalnego poziomu logowania (bez rozróżniania wielkości liter):
///  <c>FATAL</c> (0), <c>WARNING</c> (1), <c>INFO</c>/domyślny (2), <c>TRACE</c> (3) lub <c>PROFILE</c> (4).
/// </param>
/// <seealso cref="Log"/>

 Procedure StartLog(Const Path, Level : String);

 /// <summary>
 ///  Zapisuje pojedynczy wpis diagnostyczny w pliku dziennika, jeśli jego poziom mieści się w limicie.
 /// </summary>
 /// <remarks>
 ///  Wywołanie jest synchronizowane sekcją krytyczną. W przypadku braku zainicjalizowanego pliku
 ///  lub gdy <paramref name="Level"/> przekracza skonfigurowany próg, komunikat jest pomijany.
 ///  Błędy zapisu do pliku nie propagują wyjątków — komunikat jest wówczas kierowany do <c>OutputDebugString</c>.
 /// </remarks>
 /// <param name="Level">Poziom ważności komunikatu (0 = krytyczny, wyższe wartości = bardziej szczegółowe).</param>
 /// <param name="Message">Treść komunikatu zapisywana w kodowaniu UTF-8 ze znacznikiem czasu.</param>
 /// <seealso cref="StartLog"/>
 Procedure Log(Level : Integer; Const Message : String);

Implementation

 Type
  TCrashHandler = Function(Info : Pointer) : LongInt;

  Stdcall;

 Var
  FileName  : String;
  MaxLevel  : Integer = 2;
  Lock      : TCriticalSection;
  DumpPath  : String;
  DebugLib  : HMODULE;
  WriteDump : Function(Process : THandle; PID : DWORD; FileHandle : THandle; Kind : DWORD; ExceptionInfo, UserStreams, Callback : Pointer) : BOOL;
  Stdcall;
  PreviousFilter : TCrashHandler;

 Function CrashFilter(Info : Pointer) : LongInt; Stdcall;
  Type
   TDumpException = Record
    Public
     ThreadID       : DWORD;
     Pointers       : Pointer;
     ClientPointers : BOOL;
   End;
  Var
   h : THandle;
   e : TDumpException;
  Begin
   h := CreateFile(PChar(DumpPath), GENERIC_WRITE, FILE_SHARE_READ, Nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
   If h <> INVALID_HANDLE_VALUE Then
    Begin
     e.ThreadID       := GetCurrentThreadId;
     e.Pointers       := Info;
     e.ClientPointers := False;
     If Assigned(WriteDump) Then
      If Info = Nil Then
       WriteDump(GetCurrentProcess, GetCurrentProcessId, h, 0, Nil, Nil, Nil)
      Else
       WriteDump(GetCurrentProcess, GetCurrentProcessId, h, 0, @e, Nil, Nil);
     CloseHandle(h);
    End;
   Result := 0;
   If Assigned(PreviousFilter) Then
    Result := PreviousFilter(Info);
  End;

 Procedure StartLog(Const Path, Level : String);
  Begin
   DumpPath := ChangeFileExt(Path, '.dmp');
   If DebugLib = 0 Then
    Begin
     DebugLib := LoadLibrary('dbghelp.dll');
     If DebugLib <> 0 Then
      @WriteDump := GetProcAddress(DebugLib, 'MiniDumpWriteDump');
     PreviousFilter := TCrashHandler(SetUnhandledExceptionFilter(@CrashFilter));
    End;
   FileName := Path;
   If FileExists(Path) Then
    MoveFileEx(PChar(Path), PChar(Path + '.old'), MOVEFILE_REPLACE_EXISTING);
   MaxLevel := 2;
   If SameText(Level, 'FATAL') Then
    MaxLevel := 0
   Else If SameText(Level, 'WARNING') Then
    MaxLevel := 1
   Else If SameText(Level, 'TRACE') Then
    MaxLevel := 3
   Else If SameText(Level, 'PROFILE') Then
    MaxLevel := 4;
  End;

 Procedure Log(Level : Integer; Const Message : String);
  Var
   f     : TFileStream;
   Bytes : TBytes;
  Begin
   If (FileName = '') Or (Level > MaxLevel) Then
    Exit;
   Lock.Enter;
   Try
    Try
     If FileExists(FileName) Then
      f := TFileStream.Create(FileName, fmOpenReadWrite Or fmShareDenyWrite)
     Else
      f := TFileStream.Create(FileName, fmCreate);
     Try
      f.Seek(0, soEnd);
      Bytes := TEncoding.UTF8.GetBytes(FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' [' + IntToStr(Level) + '] ' + Message + sLineBreak);
      f.WriteBuffer(Bytes[0], Length(Bytes));
     Finally
      f.Free;
     End;
    Except
     OutputDebugString(PChar(Message));
    End;
   Finally
    Lock.Leave;
   End;
  End;

Initialization

 Lock := TCriticalSection.Create;

Finalization

 Lock.Free;

End.
