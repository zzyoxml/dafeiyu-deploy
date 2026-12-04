@echo off
REM ============================================================
REM  DaFeiYu QQ Bot - boot autostart (NO pause, writes a log)
REM
REM  Runs from HKCU\...\Run via autostart.vbs (hidden window).
REM  Order matters: the LLM gateway (DSH, port 8326) must be up
REM  before the bot, otherwise AstrBot starts fine but every
REM  reply fails, and nothing in start.bat notices.
REM
REM  Every stage is verified, not assumed: the log ends with
REM  "autostart done" only when astrbot is actually running and
REM  the 18901 forwarder is listening. Otherwise it says FAILED
REM  and names the stage that broke.
REM
REM  Keep this file pure ASCII - see win\README.md.
REM ============================================================
setlocal EnableExtensions
set "HERE=%~dp0"
set "LOGDIR=%HERE%logs"
set "LOG=%LOGDIR%\autostart.log"
if not exist "%LOGDIR%" mkdir "%LOGDIR%" >nul 2>&1

set "FAILED=0"

echo. >> "%LOG%"
echo ===== %DATE% %TIME% autostart begin ===== >> "%LOG%"
echo        script : %~f0 >> "%LOG%"

REM ---- tunables (pre-set in the environment to override, useful for testing) ----
if not defined START_DSH set "START_DSH=1"
if not defined DSH_EXE   set "DSH_EXE=D:\DSH NEXT\DSH NEXT.exe"
if not defined DISTRO     set "DISTRO=Ubuntu-24.04"
REM how long to wait for the LLM gateway before starting the bot anyway
if not defined GW_TRIES   set "GW_TRIES=45"
REM DSH_DATA is OPTIONAL. Leave it undefined to let DSH use the normal
REM per-user profile (the folder it uses when you double-click it). Set
REM it only for a portable install, e.g. set DSH_DATA=D:\DSHData before
REM running this script - note that it must then be set at logon too,
REM and that the folder must be the one actually in use, or DSH comes up
REM with an empty session list.

REM ===== 1) LLM gateway: DSH NEXT listens on 127.0.0.1:8326 =====
call :portup 8326
if not errorlevel 1 goto gw_ok
if not "%START_DSH%"=="1" goto gw_skip
if not exist "%DSH_EXE%" goto gw_warn

echo [dsh] starting LLM gateway >> "%LOG%"
if defined DSH_DATA set "USERPROFILE=%DSH_DATA%"
if defined DSH_DATA set "HOME=%DSH_DATA%"
start "" "%DSH_EXE%"

set /a gw_try=0
:gw_wait
set /a gw_try+=1
call :portup 8326
if not errorlevel 1 goto gw_ok
if %gw_try% geq %GW_TRIES% goto gw_warn
call :nap 2
goto gw_wait

:gw_warn
echo [dsh] WARN port 8326 still closed - bot will start, replies will fail >> "%LOG%"
echo        start DSH manually, or check "%DSH_EXE%" >> "%LOG%"
set "FAILED=1"
goto gw_done

:gw_skip
echo [dsh] gateway 8326 closed but START_DSH=0 - not starting DSH >> "%LOG%"
set "FAILED=1"
goto gw_done

:gw_ok
echo [dsh] gateway 8326 OK >> "%LOG%"

REM ===== 2) wait for WSL to be usable (docker/systemd need a few sec) =====
:gw_done
set /a wsl_try=0
:wsl_wait
set /a wsl_try+=1
wsl -d %DISTRO% -u root -- true >nul 2>&1
REM NOTE: compare against 0 as a string. "if errorlevel 1" means ">= 1",
REM so a negative exit code (WSL reports -1 when the distro is not up
REM yet) would fall through as success and the bot would be launched
REM against a dead WSL.
if not "%errorlevel%"=="0" goto wsl_retry
goto wsl_ok

:wsl_retry
if %wsl_try% geq 60 goto wsl_fail
call :nap 3
goto wsl_wait

:wsl_fail
echo [FAIL] WSL %DISTRO% not usable after %wsl_try% tries - giving up >> "%LOG%"
echo         run fix-wsl-run.bat as Administrator, then reboot >> "%LOG%"
set "FAILED=1"
goto end

:wsl_ok
echo [wsl] ready after %wsl_try% tries >> "%LOG%"

REM ===== 3) containers + anchor (the real start script, inside WSL) =====
wsl -d %DISTRO% -u root -- bash -lc "/root/start-bot.sh" >> "%LOG%" 2>&1
set "SB_RC=%errorlevel%"
if not "%SB_RC%"=="0" echo [bot] start-bot.sh exit code %SB_RC% (see the lines above) >> "%LOG%"

wsl -d %DISTRO% -u root -- bash -lc "docker inspect astrbot --format '{{.State.Status}}'" > "%LOGDIR%\autostart_state.txt" 2>&1
set "AB_STATUS=unknown"
set /p AB_STATUS=<"%LOGDIR%\autostart_state.txt"
if not defined AB_STATUS set "AB_STATUS=unknown"
echo [bot] astrbot state: %AB_STATUS% >> "%LOG%"
if /i "%AB_STATUS%"=="running" goto bot_ok
echo [FAIL] astrbot is not running - the bot will not answer >> "%LOG%"
set "FAILED=1"
goto bot_done
:bot_ok
if "%SB_RC%"=="0" goto bot_done
echo [WARN] astrbot runs, but start-bot.sh reported exit code %SB_RC% >> "%LOG%"
:bot_done

REM ===== 4) Windows-side guardian (keeps anchor + 18901 alive) =====
REM Note whether the forwarder was ALREADY listening, so a leftover
REM process cannot be mistaken for a fresh, healthy one below.
set "FWD_PRE=0"
call :portup 18901
if errorlevel 1 goto guard_go
set "FWD_PRE=1"
:guard_go
if not exist "%HERE%guard-autostart.vbs" goto no_guard
wscript.exe "%HERE%guard-autostart.vbs"
echo [guard] launched >> "%LOG%"
goto guard_done

:no_guard
echo [FAIL] guard-autostart.vbs missing - no anchor/forwarder supervision >> "%LOG%"
set "FAILED=1"

:guard_done
REM ===== 5) verify the hidden half: the 18901 forwarder =====
if "%FWD_PRE%"=="1" echo [fwd] 18901 was already listening before the guard start >> "%LOG%"
set /a fw_try=0
:fw_wait
set /a fw_try+=1
call :portup 18901
if not errorlevel 1 goto fw_ok
if %fw_try% geq 30 goto fw_warn
call :nap 2
goto fw_wait

:fw_warn
echo [FAIL] 18901 forwarder not listening - replies will fail >> "%LOG%"
echo        check "%LOGDIR%\guard.log" and logs\llm-forward.log >> "%LOG%"
set "FAILED=1"
goto end

:fw_ok
echo [fwd] 18901 forwarder OK >> "%LOG%"

:end
if "%FAILED%"=="1" goto end_failed
echo ===== %DATE% %TIME% autostart done ===== >> "%LOG%"
endlocal
exit /b 0

:end_failed
echo ===== %DATE% %TIME% autostart FAILED - see the FAIL lines above ===== >> "%LOG%"
endlocal
exit /b 1

REM ---- helper: is a TCP port listening?  call :portup <port> ----
REM The trailing space matters: findstr is a substring match, so ":8326"
REM alone would also hit a listener on 18326. Every netstat local-address
REM column is space padded, so ":PORT " pins it to the port exactly.
:portup
netstat -ano 2>nul | findstr /r /c:":%~1 " | findstr "LISTENING" >nul 2>&1
exit /b %errorlevel%

REM ---- helper: sleep N seconds without timeout.exe ----
REM "timeout /t" fails with "input redirection is not supported" when
REM stdin is redirected (measured), so it silently returns at once and
REM the retry loops spin. ping always waits: the first reply is instant,
REM hence "count = seconds + 1".
:nap
set "_n=%~1"
:nap_loop
if %_n% leq 0 goto nap_done
ping -n 2 127.0.0.1 >nul
set /a _n-=1
goto nap_loop
:nap_done
exit /b 0
