@echo off
REM ============================================================
REM  DaFeiYu QQ Bot - register / remove the logon autostart entry
REM
REM  usage:  autostart-install.bat             install (default)
REM          autostart-install.bat uninstall   remove
REM
REM  What it registers (HKCU, so no admin needed):
REM      HKCU\Software\Microsoft\Windows\CurrentVersion\Run
REM        DaFeiYuBotAutostart = wscript.exe "<here>\autostart.vbs"
REM
REM  The vbs (not the .bat) is the target so no console window
REM  flashes at logon. Paths are resolved from %~dp0, so the
REM  folder can be moved/renamed and this can simply be re-run.
REM
REM  Keep this file pure ASCII - see win\README.md.
REM ============================================================
REM Delayed expansion is needed for the path below: see :install.
setlocal EnableExtensions EnableDelayedExpansion
set "HERE=%~dp0"
set "KEY=HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
set "NAME=DaFeiYuBotAutostart"
set "MODE=%~1"
if "%MODE%"=="" set "MODE=install"

if /i "%MODE%"=="install" goto install
if /i "%MODE%"=="uninstall" goto uninstall
echo Unknown argument: %MODE%
echo Usage: %~nx0 [install^|uninstall]
exit /b 2

:install
if not exist "%HERE%autostart.vbs" (
  echo [FAIL] autostart.vbs not found next to this script
  exit /b 1
)
REM reg.exe needs \" for a literal quote inside /d, otherwise cmd strips
REM them and a target living under "C:\Program Files\..." would break.
REM
REM The value is built through !delayed! expansion on purpose. With plain
REM %HERE% the folder gets substituted BEFORE cmd splits the line, so a
REM folder containing '&' (e.g. "D:\bot & tools\dafeiyu") turns into a
REM command separator: measured, it stores a truncated
REM   wscript.exe "D:\bot
REM and the autostart silently never runs. Delayed expansion injects the
REM finished string after parsing and survives spaces, '&' and '%'.
set "TARGET=wscript.exe \"!HERE!autostart.vbs\""
reg add "%KEY%" /v "%NAME%" /t REG_SZ /d "!TARGET!" /f >nul
if errorlevel 1 (
  echo [FAIL] could not write %KEY%\%NAME%
  exit /b 1
)
set "CHECK="
for /f "tokens=2,*" %%a in ('reg query "%KEY%" /v "%NAME%" 2^>nul ^| findstr /i "%NAME%"') do set "CHECK=%%b"
echo [OK] autostart registered
echo      key   : %KEY%\%NAME%
echo      value : !CHECK!
REM Compare against an expectation built the same way reg query renders it
REM (plain quotes, not the \" used for the command line). Comparing CHECK
REM to TARGET directly would always say "mismatch": one carries \" and one
REM carries ". Measured - that false alarm is what shipped in the first
REM version of this script.
set "EXPECT=wscript.exe "!HERE!autostart.vbs""
if "!CHECK!"=="!EXPECT!" goto install_ok
REM Escape the apostrophe-free wording: this text sits inside an if( )
REM block, where an unescaped ' starts a quoted string and eats the line.
echo.
echo [WARN] what Windows stored does not match what was written.
echo        Re-run this script from a folder without ^& or %% in its path,
echo        or register the value by hand.
:install_ok
echo.
echo Takes effect at the next logon. To try it right now:
echo      wscript.exe "!HERE!autostart.vbs"
echo Log: "!HERE!logs\autostart.log"
echo Remove with: autostart-install.bat uninstall
exit /b 0

:uninstall
reg query "%KEY%" /v "%NAME%" >nul 2>&1
if errorlevel 1 (
  echo [SKIP] not registered - nothing to remove
  exit /b 0
)
reg delete "%KEY%" /v "%NAME%" /f >nul
if errorlevel 1 (
  echo [FAIL] could not delete %KEY%\%NAME%
  exit /b 1
)
echo [OK] autostart removed
echo      the bot will no longer start by itself at logon
exit /b 0
