# usb-code-agent

A self-contained, portable AI coding agent that runs entirely off a USB
drive — bundled Node.js runtime, a local LLM gateway, and a terminal
coding assistant, with **zero writes to the host machine's npm/node
global state or user profile**. Plug the drive into a machine, run one
launcher script, and you have a working coding agent talking to free-tier
LLM providers — nothing installed on the host, nothing left behind.

This is **not** a fork or redistribution of either upstream project. It's
a thin layer of launcher scripts, environment isolation, and setup
tooling that fetches and wires together two existing open-source tools:

- **[OmniRoute](https://github.com/diegosouzapw/OmniRoute)** — a local
  multi-provider LLM gateway/proxy. All credit to its maintainers.
- **[opencode](https://github.com/anomalyco/opencode)** (npm package
  `opencode-ai`) — a terminal-based AI coding agent. All credit to its
  maintainers.

Neither project's authors are affiliated with this repository, and this
repository is not an official distribution channel for either. See
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for their license terms.


## Status

| Platform | Status |
|---|---|
| **Windows (win-x64)** | Fully built and tested end-to-end: install, launch, provider connection (Kiro OAuth), real completions routed through the gateway, and usage correctly logged in the dashboard. |
| **macOS (Apple Silicon)** | Planned, not yet built. The exact install checklist this repo will turn into `setup-mac.sh` is documented and battle-tested on Windows already — see [docs/mac-linux-checklist.md](docs/mac-linux-checklist.md). It hasn't been run on real Mac hardware yet, so treat it as a working reference, not a finished script. |
| **Linux (x64)** | Planned, not yet built. Same checklist covers Linux; also not yet run on real hardware. |

Native/compiled components (the gateway's optional SQLite driver, the
coding agent's compiled binary) can't be cross-installed from Windows —
the Mac and Linux legs need to actually run their own `npm install` on
that hardware. `launch-mac.command` and `launch-linux.sh` exist and
handle the runtime side (env isolation, exec-bit fallback for exFAT,
etc.), but the install step for those platforms hasn't been exercised
for real yet.


## Why a USB drive

The idea: keep a fully working AI coding setup — runtime, gateway, and
agent — on a drive you can carry between machines, without touching any
of those machines' installed Node, npm global packages, or shell
profile. Every credential, cache, and piece of state lives on the drive
itself, scoped per-OS/per-arch, and is portable across Windows, macOS,
and Linux by design (exFAT-formatted for cross-OS compatibility).


## How it works

Each OS/arch gets its own fully isolated folder (`apps/win-x64/`,
`apps/mac-arm64/`, `apps/linux-x64/`), each containing:

- A bundled, portable Node.js runtime — the host's own Node/npm is
  never touched or referenced.
- A scoped npm install of OmniRoute and opencode-ai under that folder's
  own `node_modules` (via `npm_config_prefix`, never global).
- A redirected fake `HOME`/`APPDATA`/`XDG_*` tree, so anything either
  tool would normally write to the real user profile lands inside the
  drive instead.
- Its own npm cache, temp directory, and OmniRoute data directory
  (config, SQLite database, logs, secrets).

The launcher script for each platform sets all of this up as
environment variables scoped to the processes it starts, brings up
OmniRoute (the gateway) on `127.0.0.1:20128`, waits for it to be ready,
then starts opencode pointed at it.

exFAT can't hold symlinks on any OS, so installs use
`npm_config_bin_links=false` (or leave bin-links alone during a
build-time SSD staging step, then just don't copy the resulting
symlinks — see the setup script) and launchers invoke each package's
entry file directly by path rather than through a `node_modules/.bin`
shim.


## Quick start (Windows)

1. Format a USB drive as exFAT.
2. Clone this repo onto your own machine (not the drive) and run the
   setup script, pointing it at the drive:
   ```
   setup.cmd F:\
   ```
   This fetches a portable Node runtime and does a fresh `npm install`
   of `omniroute` and `opencode-ai` — nothing here is vendored or
   copied from a pre-built copy. It stages the install on your local
   disk first and bulk-copies the result onto the drive (exFAT's
   small-file write throughput is too poor for npm to install directly
   onto it — this generally takes over an hour and can hang entirely
   for a large dependency tree).
3. Copy `launch.cmd`, `.env.example`, and the templated `opencode.json`
   from this repo onto the drive root / config location the setup
   script sets up.
4. Eject, plug the drive into any Windows machine, double-click
   `launch.cmd`.
5. First run: log into the OmniRoute dashboard at
   `http://127.0.0.1:20128` using the password `setup.cmd` generates,
   and connect at least one free-tier provider (Kiro via OAuth device
   login, or another provider of your choice) before trying to chat —
   nothing will complete without a connected provider's real
   credentials.

macOS and Linux: not yet available as scripts. See Status above.


## Configuration

- `.env.example` — copy to `apps/<arch>/data/.env` and fill in
  generated secrets (commands included in the file). Never commit the
  real `.env`.
- `opencode.json` (this repo's copy is a template) — points opencode
  at the local gateway (`http://127.0.0.1:20128/v1`) under a custom
  `omniroute` provider. Add model IDs to its `provider.omniroute.models`
  object as you connect providers — opencode only accepts models it
  already knows about from this file, even if the gateway itself
  supports more.


## Known issues

- `opencode run` (the non-interactive one-shot CLI mode) hangs
  reliably on Windows — root-caused to a bug isolated to that specific
  subcommand's init path, not this project's environment/isolation
  layer. Normal usage (the interactive TUI, or `opencode serve` +
  its HTTP API) is unaffected. Track upstream for a fix.
- The interactive TUI's default model comes from a *separate*
  "recently used" state file
  (`apps/<arch>/home/.local/state/opencode/model.json`), not just
  `opencode.json`'s top-level `model` key — if the TUI ever shows a
  different default than what's configured, check that file too.


## License

The scripts and documentation in this repository are MIT-licensed —
see [LICENSE](LICENSE). That license covers only what's actually in
this repo; it does not extend to OmniRoute or opencode, which are
fetched fresh at setup time under their own MIT licenses (reproduced
in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)).
