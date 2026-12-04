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
setlocal EnableExtensions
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
set VALUE=wscript.exe \"%HERE%autostart.vbs\"
reg add "%KEY%" /v "%NAME%" /t REG_SZ /d "%VALUE%" /f >nul
if errorlevel 1 (
  echo [FAIL] could not write %KEY%\%NAME%
  exit /b 1
)
for /f "tokens=2,*" %%a in ('reg query "%KEY%" /v "%NAME%" 2^>nul ^| findstr /i "%NAME%"') do set "CHECK=%%b"
echo [OK] autostart registered
echo      key   : %KEY%\%NAME%
echo      value : %CHECK%
echo.
echo Takes effect at the next logon. To try it right now:
echo      wscript.exe "%HERE%autostart.vbs"
echo Log: "%HERE%logs\autostart.log"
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
