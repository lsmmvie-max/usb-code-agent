#!/bin/bash
# ============================================================
# Portable AI Coding Agent - macOS (Apple Silicon) launcher
# Runs entirely off this drive: bundled Node, scoped npm,
# redirected HOME/XDG dirs, on-drive OmniRoute + OpenCode data.
# Zero writes to the host's npm/node global state or ~/.
#
# NOTE (Gatekeeper): the first time you run this, macOS may refuse
# to execute the bundled 'node' binary ("cannot be opened because
# the developer cannot be verified"). If that happens: System
# Settings > Privacy & Security > scroll down > "Open Anyway" next
# to the blocked item, then re-run this script. You only need to
# do this once per binary.
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPROOT="$SCRIPT_DIR/apps/mac-arm64"
NODEDIR="$APPROOT/node"
HOMEDIR="$APPROOT/home"

NODE_BIN="$NODEDIR/bin/node"

# --- exFAT exec-bit fallback ---
# exFAT stores no POSIX permission bits. Most macOS exFAT mounts present
# files as rwxrwxrwx, but if a hardened/manual mount strips +x, copy the
# node runtime to a native-filesystem tmp dir and run from there instead.
if [ ! -x "$NODE_BIN" ]; then
  echo "Bundled node is not executable in place (exFAT mount stripped +x)."
  echo "Copying node runtime to a local tmp dir as a fallback..."
  FALLBACK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/portable-node.XXXXXX")"
  cp -R "$NODEDIR" "$FALLBACK_DIR/node"
  chmod -R +x "$FALLBACK_DIR/node/bin"
  NODE_BIN="$FALLBACK_DIR/node/bin/node"
fi

# --- Redirect host-identity / config paths onto the drive ---
export HOME="$HOMEDIR"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export TMPDIR="$APPROOT/tmp/"

mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$TMPDIR"

# --- npm scoping: no global/host writes, ever ---
export npm_config_prefix="$APPROOT/app"
export npm_config_cache="$APPROOT/npm-cache"
export npm_config_userconfig="$HOME/.npmrc"
export npm_config_globalconfig="$APPROOT/etc/npmrc"
export npm_config_devdir="$HOME/.node-gyp"
export npm_config_bin_links="false"   # exFAT can't hold symlinks/shims
mkdir -p "$APPROOT/etc"

# --- OmniRoute: all state stays on-drive ---
export DATA_DIR="$APPROOT/data"
export PORT="${PORT:-20128}"
export OMNIROUTE_SKIP_POSTINSTALL=1
# Skipping the native better-sqlite3 build means OmniRoute falls back to the
# pure-JS sql.js (WASM) driver, which loads the whole DB file into WASM
# memory instead of streaming it. Default Node heap is too small for this
# once the DB grows past a trivial size -- raise it or every request 500s
# with "[DB] out of memory while probing storage.sqlite".
export NODE_OPTIONS="--max-old-space-size=4096"

# --- OpenCode: config stays on-drive ---
export OPENCODE_CONFIG_DIR="$HOME/.config/opencode"
mkdir -p "$OPENCODE_CONFIG_DIR"

# --- Use ONLY the bundled node; host node/npm never touched ---
export PATH="$NODEDIR/bin:$PATH"

OMNI_ENTRY="$APPROOT/app/node_modules/omniroute/bin/omniroute.mjs"
# OpenCode ships as a standalone compiled binary (Bun-compiled, confirmed on
# win-x64 as bin/opencode.exe), not a JS file -- run directly, no Node
# involved. Verify this exact path once installed natively on this machine
# (Step 5/README): check node_modules/opencode-ai/package.json -> "bin".
OPENCODE_ENTRY="$APPROOT/app/node_modules/opencode-ai/bin/opencode"

# The OpenCode binary needs its own exec bit too (same exFAT caveat as node).
if [ -f "$OPENCODE_ENTRY" ] && [ ! -x "$OPENCODE_ENTRY" ]; then
  FALLBACK_OC_DIR="$(mktemp -d "${TMPDIR:-/tmp}/portable-opencode.XXXXXX")"
  cp "$OPENCODE_ENTRY" "$FALLBACK_OC_DIR/opencode"
  chmod +x "$FALLBACK_OC_DIR/opencode"
  OPENCODE_ENTRY="$FALLBACK_OC_DIR/opencode"
fi

if [ ! -f "$OMNI_ENTRY" ]; then
  echo "[ERROR] OmniRoute is not installed yet at: $OMNI_ENTRY"
  echo "Run the install step from README.txt on THIS machine first"
  echo "(native modules can't be cross-installed from Windows)."
  read -p "Press Enter to close..." _
  exit 1
fi

echo "Starting OmniRoute on port $PORT (bundled Node, no host Node used)..."
"$NODE_BIN" "$OMNI_ENTRY" &
OMNI_PID=$!
trap 'kill "$OMNI_PID" 2>/dev/null' EXIT

echo "Waiting for OmniRoute to come up..."
for i in $(seq 1 30); do
  if (exec 3<>"/dev/tcp/127.0.0.1/$PORT") 2>/dev/null; then
    exec 3<&- 3>&-
    break
  fi
  sleep 1
done

if [ ! -f "$OPENCODE_ENTRY" ]; then
  echo "[WARN] OpenCode is not installed yet at: $OPENCODE_ENTRY"
  echo "OmniRoute is running standalone on http://127.0.0.1:$PORT"
  echo "Install OpenCode per README.txt to launch the coding CLI automatically."
  read -p "Press Enter to close (this will stop OmniRoute)..." _
  exit 0
fi

echo "Starting OpenCode..."
"$OPENCODE_ENTRY"
