@echo off
REM ============================================================
REM  usb-code-agent - Windows (win-x64) setup script
REM
REM  Fetches a portable Node runtime, then installs OmniRoute +
REM  opencode-ai FRESH from npm (nothing here is vendored/copied
REM  from a pre-built copy) onto the target drive.
REM
REM  Usage:  setup.cmd <drive-letter-or-path>
REM  Example:  setup.cmd F:\
REM
REM  Run this from a machine with a fast internal disk -- it stages
REM  the npm install locally first, because exFAT's small-file write
REM  throughput is far too poor for npm to install directly onto a
REM  USB drive (confirmed: a large tree like OmniRoute's ~1,150
REM  packages will hang for over an hour and may never finish).
REM ============================================================
setlocal enabledelayedexpansion

if "%~1"=="" (
  echo Usage: setup.cmd ^<drive-letter-or-path^>
  echo Example: setup.cmd F:\
  exit /b 1
)

set "DRIVE=%~1"
if not "%DRIVE:~-1%"=="\" set "DRIVE=%DRIVE%\"

set "NODE_VERSION=24.18.0"
set "APPROOT=%DRIVE%apps\win-x64"
set "NODEDIR=%APPROOT%\node"
set "STAGE=%TEMP%\usb-code-agent-stage-%RANDOM%"

echo ============================================================
echo  Target drive: %DRIVE%
echo  Staging dir:  %STAGE%
echo ============================================================
echo.

REM --- 1. Create directory tree on the drive ---
echo [1/8] Creating directory tree on %DRIVE% ...
for %%D in (node app home npm-cache tmp data etc) do (
  if not exist "%APPROOT%\%%D" mkdir "%APPROOT%\%%D"
)
if not exist "%DRIVE%shared" mkdir "%DRIVE%shared"
if not exist "%APPROOT%\home\AppData\Roaming" mkdir "%APPROOT%\home\AppData\Roaming"
if not exist "%APPROOT%\home\AppData\Local" mkdir "%APPROOT%\home\AppData\Local"
if not exist "%APPROOT%\home\.config\opencode" mkdir "%APPROOT%\home\.config\opencode"

REM --- 2. Fetch portable Node (with checksum verification) ---
if exist "%NODEDIR%\node.exe" (
  echo [2/8] Bundled Node already present, skipping fetch.
) else (
  echo [2/8] Fetching portable Node %NODE_VERSION% ...
  mkdir "%STAGE%" 2>nul
  set "NODEZIP=node-v%NODE_VERSION%-win-x64.zip"
  curl.exe -sSL -o "%STAGE%\!NODEZIP!" "https://nodejs.org/dist/v%NODE_VERSION%/!NODEZIP!"
  curl.exe -sSL -o "%STAGE%\SHASUMS256.txt" "https://nodejs.org/dist/v%NODE_VERSION%/SHASUMS256.txt"

  echo   Verifying checksum ...
  for /f "tokens=1" %%H in ('certutil -hashfile "%STAGE%\!NODEZIP!" SHA256 ^| findstr /r "^[0-9a-f]"') do set "ACTUAL_HASH=%%H"
  for /f "tokens=1" %%H in ('findstr /c:"!NODEZIP!" "%STAGE%\SHASUMS256.txt"') do set "EXPECTED_HASH=%%H"
  if /i not "!ACTUAL_HASH!"=="!EXPECTED_HASH!" (
    echo   CHECKSUM MISMATCH - aborting. Expected !EXPECTED_HASH!, got !ACTUAL_HASH!
    exit /b 1
  )
  echo   Checksum OK.

  echo   Extracting ...
  tar -xf "%STAGE%\!NODEZIP!" -C "%STAGE%"
  xcopy /E /I /Y "%STAGE%\node-v%NODE_VERSION%-win-x64\*" "%NODEDIR%\" >nul
  rmdir /S /Q "%STAGE%" 2>nul
)

"%NODEDIR%\node.exe" -v
echo.

REM --- 3. Stage npm install on local disk (NOT the drive) ---
echo [3/8] Staging npm install locally ...
set "STAGE=%TEMP%\usb-code-agent-stage-%RANDOM%"
mkdir "%STAGE%\app" 2>nul
mkdir "%STAGE%\npm-cache" 2>nul
mkdir "%STAGE%\home\AppData\Roaming" 2>nul
mkdir "%STAGE%\home\AppData\Local" 2>nul
mkdir "%STAGE%\tmp" 2>nul

REM IMPORTANT: do NOT set npm_config_bin_links=false here. It breaks
REM better-sqlite3's own prebuild-install step (it can't resolve
REM itself without a bin-links shim), silently falls back to a
REM node-gyp compile, fails without a build toolchain, and npm drops
REM it as a failed OPTIONAL dependency with no error -- OmniRoute then
REM silently degrades to a broken pure-JS DB driver that OOMs on any
REM real database. Leave bin-links at its default during staging; the
REM resulting symlinks simply won't survive the copy onto exFAT later,
REM which is fine since nothing here depends on them.
set "USERPROFILE=%STAGE%\home"
set "APPDATA=%STAGE%\home\AppData\Roaming"
set "LOCALAPPDATA=%STAGE%\home\AppData\Local"
set "TEMP_OLD=%TEMP%"
set "TEMP=%STAGE%\tmp"
set "TMP=%STAGE%\tmp"
set "npm_config_prefix=%STAGE%\app"
set "npm_config_cache=%STAGE%\npm-cache"
set "DATA_DIR=%STAGE%\data"
set "OMNIROUTE_SKIP_POSTINSTALL=1"
set "PATH=%NODEDIR%"

echo   Running npm install (this takes a few minutes) ...
"%NODEDIR%\node.exe" "%NODEDIR%\node_modules\npm\bin\npm-cli.js" install omniroute opencode-ai --prefix "%STAGE%\app" --loglevel=error
if errorlevel 1 (
  echo   npm install failed - check the output above.
  exit /b 1
)

REM --- 4. Verify better-sqlite3 got its native binary ---
echo [4/8] Verifying better-sqlite3 native binary ...
set "SQLITE_FOUND="
for /r "%STAGE%\app\node_modules\better-sqlite3" %%F in (*.node) do set "SQLITE_FOUND=1"
if not defined SQLITE_FOUND (
  echo   WARNING: better-sqlite3 has no native binary. OmniRoute will
  echo   fall back to a pure-JS SQLite driver that is known to OOM on
  echo   real databases. Check the npm install output above for a
  echo   prebuild-install / node-gyp failure before proceeding.
  echo   Continuing anyway, but this should be fixed.
) else (
  echo   OK - native binary present.
)

REM --- 5. Verify the staged install actually runs ---
echo [5/8] Smoke-testing the staged install ...
"%NODEDIR%\node.exe" "%STAGE%\app\node_modules\omniroute\bin\omniroute.mjs" --version
if errorlevel 1 (
  echo   omniroute failed to run - aborting before copying to drive.
  exit /b 1
)

REM --- 6. Bulk-copy onto the drive ---
echo [6/8] Copying install onto %APPROOT%\app ...
robocopy "%STAGE%\app" "%APPROOT%\app" /MIR /MT:8 /NFL /NDL /NP /R:2 /W:2 >nul
if errorlevel 8 (
  echo   robocopy reported a real error ^(code %errorlevel%^) - check the drive.
  exit /b 1
)
rmdir /S /Q "%STAGE%" 2>nul
set "TEMP=%TEMP_OLD%"
set "TMP=%TEMP_OLD%"

REM --- 7. Install the omniroute custom provider's SDK for opencode ---
echo [7/8] Installing OpenCode's custom-provider SDK package ...
set "USERPROFILE=%APPROOT%\home"
set "APPDATA=%APPROOT%\home\AppData\Roaming"
set "LOCALAPPDATA=%APPROOT%\home\AppData\Local"
set "npm_config_prefix="
set "npm_config_cache=%APPROOT%\npm-cache"
set "npm_config_bin_links=false"
pushd "%APPROOT%\home\.config\opencode"
"%NODEDIR%\node.exe" "%NODEDIR%\node_modules\npm\bin\npm-cli.js" install @ai-sdk/openai-compatible --save --loglevel=error
popd

REM --- 8. Generate fresh secrets and seed data\.env ---
echo [8/8] Generating fresh secrets ...
for /f %%S in ('"%NODEDIR%\node.exe" -e "console.log(require('crypto').randomBytes(48).toString('base64'))"') do set "JWT_SECRET=%%S"
for /f %%S in ('"%NODEDIR%\node.exe" -e "console.log(require('crypto').randomBytes(32).toString('hex'))"') do set "API_KEY_SECRET=%%S"
for /f %%S in ('"%NODEDIR%\node.exe" -e "console.log(require('crypto').randomBytes(32).toString('hex'))"') do set "STORAGE_KEY=%%S"
for /f %%S in ('"%NODEDIR%\node.exe" -e "console.log(require('crypto').randomBytes(9).toString('base64').replace(/[+/=]/g,''))"') do set "INIT_PASS=%%S"

(
  echo PORT=20128
  echo JWT_SECRET=%JWT_SECRET%
  echo API_KEY_SECRET=%API_KEY_SECRET%
  echo STORAGE_ENCRYPTION_KEY=%STORAGE_KEY%
  echo INITIAL_PASSWORD=%INIT_PASS%
  echo NODE_ENV=production
) > "%APPROOT%\data\.env"

copy /Y "%~dp0opencode.json" "%APPROOT%\home\.config\opencode\opencode.json" >nul

echo.
echo ============================================================
echo  Setup complete.
echo.
echo  Dashboard URL:     http://127.0.0.1:20128
echo  Initial password:  %INIT_PASS%
echo    ^(also saved in %APPROOT%\data\.env -- back this up somewhere
echo     safe, it will NOT be shown again by this script^)
echo.
echo  Next steps:
echo    1. Copy launch.cmd from this repo onto %DRIVE%
echo    2. Double-click launch.cmd to start OmniRoute + opencode
echo    3. Log into the dashboard and connect a provider (Kiro OAuth,
echo       LongCat API key, or another free-tier provider) -- nothing
echo       works until one has real credentials
echo    4. Add that provider's model IDs to opencode.json's
echo       provider.omniroute.models before trying to chat -- see
echo       README.md for why this step is required
echo ============================================================

endlocal
