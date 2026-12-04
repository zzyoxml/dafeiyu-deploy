@echo off
REM ============================================================
REM  DaFeiYu QQ Bot - boot autostart (NO pause, writes a log)
REM
REM  Runs from HKCU\...\Run via autostart.vbs (hidden window).
REM  Order matters: the LLM gateway (DSH, port 8326) must be up
REM  before the bot, otherwise AstrBot starts fine but every
REM  reply fails, and nothing in start.bat notices.
REM
REM  Keep this file pure ASCII - see win\README.md.
REM ============================================================
setlocal EnableExtensions
set "HERE=%~dp0"
set "LOGDIR=%HERE%logs"
set "LOG=%LOGDIR%\autostart.log"
if not exist "%LOGDIR%" mkdir "%LOGDIR%" >nul 2>&1

echo. >> "%LOG%"
echo ===== %DATE% %TIME% autostart begin ===== >> "%LOG%"

REM ---- tunables (pre-set in the environment to override, useful for testing) ----
if not defined START_DSH set "START_DSH=1"
if not defined DSH_EXE   set "DSH_EXE=D:\DSH NEXT\DSH NEXT.exe"
if not defined DSH_DATA  set "DSH_DATA=D:\DSHData"
if not defined DISTRO     set "DISTRO=Ubuntu-24.04"
REM how long to wait for the LLM gateway before starting the bot anyway
if not defined GW_TRIES   set "GW_TRIES=45"

REM ===== 1) LLM gateway: DSH NEXT listens on 127.0.0.1:8326 =====
call :portup 8326
if not errorlevel 1 goto gw_ok
if not "%START_DSH%"=="1" goto gw_skip
if not exist "%DSH_EXE%" goto gw_warn

echo [dsh] starting LLM gateway >> "%LOG%"
set "USERPROFILE=%DSH_DATA%"
set "HOME=%DSH_DATA%"
start "" "%DSH_EXE%"

set /a gw_try=0
:gw_wait
set /a gw_try+=1
call :portup 8326
if not errorlevel 1 goto gw_ok
if %gw_try% geq %GW_TRIES% goto gw_warn
timeout /t 2 /nobreak >nul
goto gw_wait

:gw_warn
echo [dsh] WARN port 8326 still closed - bot will start, replies will fail >> "%LOG%"
echo        start DSH manually, or check "D:\DSH NEXT\DSH NEXT.exe" >> "%LOG%"
goto gw_done

:gw_skip
echo [dsh] gateway 8326 closed but START_DSH=0 - not starting DSH >> "%LOG%"
goto gw_done

:gw_ok
echo [dsh] gateway 8326 OK >> "%LOG%"

REM ===== 2) wait for WSL to be usable (docker/systemd need a few sec) =====
:gw_done
set /a wsl_try=0
:wsl_wait
set /a wsl_try+=1
wsl -d %DISTRO% -u root -- true >nul 2>&1
if not errorlevel 1 goto wsl_ok
if %wsl_try% geq 60 goto wsl_fail
timeout /t 3 /nobreak >nul
goto wsl_wait

:wsl_fail
echo [FAIL] WSL %DISTRO% not usable after 180s - giving up >> "%LOG%"
echo         run fix-wsl-run.bat as Administrator, then reboot >> "%LOG%"
goto end

:wsl_ok
echo [wsl] ready after %wsl_try% tries >> "%LOG%"

REM ===== 3) containers + anchor (the real start script, inside WSL) =====
wsl -d %DISTRO% -u root -- bash -lc "/root/start-bot.sh" >> "%LOG%" 2>&1

wsl -d %DISTRO% -u root -- bash -lc "docker inspect astrbot --format '{{.State.Status}}'" > "%LOGDIR%\autostart_state.txt" 2>&1
set "AB_STATUS=unknown"
set /p AB_STATUS=<"%LOGDIR%\autostart_state.txt"
echo [bot] astrbot state: %AB_STATUS% >> "%LOG%"

REM ===== 4) Windows-side guardian (keeps anchor + 18901 alive) =====
if not exist "%HERE%guard-autostart.vbs" goto no_guard
wscript.exe "%HERE%guard-autostart.vbs"
echo [guard] launched >> "%LOG%"
goto guard_done

:no_guard
echo [guard] guard-autostart.vbs missing >> "%LOG%"

:guard_done
REM ===== 5) verify the hidden half: the 18901 forwarder =====
set /a fw_try=0
:fw_wait
set /a fw_try+=1
call :portup 18901
if not errorlevel 1 goto fw_ok
if %fw_try% geq 30 goto fw_warn
timeout /t 2 /nobreak >nul
goto fw_wait

:fw_warn
echo [fwd] WARN 18901 not listening - check logs\guard.log >> "%LOG%"
goto end

:fw_ok
echo [fwd] 18901 forwarder OK >> "%LOG%"
echo ===== %DATE% %TIME% autostart done ===== >> "%LOG%"
goto end

:end
endlocal
exit /b 0

REM ---- helper: is a TCP port listening?  call :portup <port> ----
REM The trailing space matters: findstr is a substring match, so ":8326"
REM alone would also hit a listener on 18326. Every netstat local-address
REM column is space padded, so ":PORT " pins it to the port exactly.
:portup
netstat -ano 2>nul | findstr /r /c:":%~1 " | findstr "LISTENING" >nul 2>&1
exit /b %errorlevel%
