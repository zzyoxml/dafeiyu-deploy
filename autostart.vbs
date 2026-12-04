' DaFeiYu QQ Bot - boot autostart shim
'
' Registered in  HKCU\Software\Microsoft\Windows\CurrentVersion\Run
' as:  wscript.exe "<path>\autostart.vbs"
'
' Why a VBS instead of pointing Run at the .bat directly:
'   a console .bat launched from Run flashes a black window on every
'   logon. WshShell.Run with window style 0 keeps it invisible.
'
' Why not WshShell.Exec: Exec ties the child lifetime to the parent and
'   blocks wscript. Run with a wait=false detaches properly; wscript
'   exits immediately and autostart.bat keeps going on its own.
'
' This file locates itself via WScript.ScriptFullName, so the project
' folder can be moved or renamed without editing anything.

Option Explicit

Dim fso, sh, here, batPath, logPath, msg
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")

here = fso.GetParentFolderName(WScript.ScriptFullName)
batPath = here & "\autostart.bat"

If Not fso.FileExists(batPath) Then
  ' Stay silent at logon, but leave a trace: otherwise a renamed or
  ' moved project folder makes autostart die without any sign at all.
  On Error Resume Next
  logPath = sh.ExpandEnvironmentStrings("%TEMP%") & "\dafeiyu-autostart.log"
  msg = Now & " autostart.vbs: missing " & batPath & vbCrLf
  Dim f
  Set f = fso.OpenTextFile(logPath, 8, True)
  f.Write msg
  f.Close
  If Err.Number <> 0 Then Err.Clear
  On Error Goto 0
  WScript.Quit 1
End If

sh.CurrentDirectory = here

' cmd /c so the .bat runs under cmd.exe (exit /b, set /p need it).
sh.Run "cmd /c """ & batPath & """", 0, False

Set sh  = Nothing
Set fso = Nothing
