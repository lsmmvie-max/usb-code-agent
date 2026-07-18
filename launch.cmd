@echo off
REM ============================================================
REM  Portable AI Coding Agent - Windows (x64) launcher
REM  Runs entirely off this drive: bundled Node, scoped npm,
REM  redirected HOME/APPDATA, on-drive OmniRoute + OpenCode data.
REM  Zero writes to the host's npm/node global state or user profile.
REM ============================================================
setlocal enabledelayedexpansion

set "DRIVE=%~dp0"
set "APPROOT=%DRIVE%apps\win-x64"
set "NODEDIR=%APPROOT%\node"
set "HOMEDIR=%APPROOT%\home"

REM --- Redirect host-identity / profile paths onto the drive ---
set "USERPROFILE=%HOMEDIR%"
set "HOMEDRIVE=%DRIVE:~0,2%"
set "HOMEPATH=\apps\win-x64\home"
set "APPDATA=%HOMEDIR%\AppData\Roaming"
set "LOCALAPPDATA=%HOMEDIR%\AppData\Local"
set "TEMP=%APPROOT%\tmp"
set "TMP=%APPROOT%\tmp"

REM --- npm scoping: no global/host writes, ever ---
set "npm_config_prefix=%APPROOT%\app"
set "npm_config_cache=%APPROOT%\npm-cache"
set "npm_config_userconfig=%HOMEDIR%\.npmrc"
set "npm_config_globalconfig=%APPROOT%\etc\npmrc"
set "npm_config_devdir=%HOMEDIR%\.node-gyp"
set "npm_config_bin_links=false"

REM --- OmniRoute: all state stays on-drive ---
set "DATA_DIR=%APPROOT%\data"
if not defined PORT set "PORT=20128"
set "OMNIROUTE_SKIP_POSTINSTALL=1"
REM Skipping the native better-sqlite3 build means OmniRoute falls back to
REM the pure-JS sql.js (WASM) driver, which loads the whole DB file into
REM WASM memory instead of streaming it. Default Node heap is too small for
REM this once the DB grows past a trivial size -- raise it or every request
REM 500s with "[DB] out of memory while probing storage.sqlite".
set "NODE_OPTIONS=--max-old-space-size=4096"

REM --- OpenCode: config stays on-drive ---
set "OPENCODE_CONFIG_DIR=%HOMEDIR%\.config\opencode"

REM --- Make sure redirected dirs exist ---
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
if not exist "%TEMP%" mkdir "%TEMP%"
if not exist "%OPENCODE_CONFIG_DIR%" mkdir "%OPENCODE_CONFIG_DIR%"
if not exist "%APPROOT%\etc" mkdir "%APPROOT%\etc"

REM --- Use ONLY the bundled node; host node/npm never touched ---
set "PATH=%NODEDIR%"

set "OMNI_ENTRY=%APPROOT%\app\node_modules\omniroute\bin\omniroute.mjs"
REM OpenCode ships as a standalone compiled binary (Bun-compiled), not a JS
REM file -- it is run directly, with no Node involved.
set "OPENCODE_ENTRY=%APPROOT%\app\node_modules\opencode-ai\bin\opencode.exe"

if not exist "%OMNI_ENTRY%" (
  echo [ERROR] OmniRoute is not installed yet at:
  echo   %OMNI_ENTRY%
  echo Run the install step from README.txt first.
  pause
  exit /b 1
)

echo Starting OmniRoute on port %PORT% (bundled Node, no host Node used)...
start "OmniRoute" /D "%APPROOT%" "%NODEDIR%\node.exe" "%OMNI_ENTRY%"

echo Waiting for OmniRoute to come up...
set "READY=0"
for /L %%i in (1,1,30) do (
  if "!READY!"=="0" (
    powershell -NoProfile -Command "try { (New-Object Net.Sockets.TcpClient('127.0.0.1', %PORT%)).Close(); exit 0 } catch { exit 1 }" >nul 2>&1
    if not errorlevel 1 set "READY=1"
    if "!READY!"=="0" timeout /t 1 /nobreak >nul
  )
)

if not exist "%OPENCODE_ENTRY%" (
  echo [WARN] OpenCode is not installed yet at:
  echo   %OPENCODE_ENTRY%
  echo OmniRoute is running standalone on http://127.0.0.1:%PORT%
  echo Install OpenCode per README.txt to launch the coding CLI automatically.
  pause
  exit /b 0
)

echo Starting OpenCode...
"%OPENCODE_ENTRY%"

endlocal
