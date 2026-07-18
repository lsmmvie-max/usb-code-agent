# Mac / Linux install checklist (working reference, not yet a script)

This is the procedure that built and verified the Windows (`win-x64`)
leg of this project, generalized for `mac-arm64` / `linux-x64`. It has
**not** been run on real Mac or Linux hardware yet — treat it as the
reference this repo's `setup-mac.sh` / `setup-linux.sh` will be written
from once someone actually runs it end-to-end on that hardware, not as
a finished, tested script.

Native/compiled components (the gateway's optional native SQLite
driver, the coding agent's compiled binary) can't be cross-installed
from Windows — this has to run on the real target machine.

- [ ] **1. Stage on the machine's own fast disk first, not the drive.**
      exFAT's small-file write throughput is far too poor for `npm
      install` to run directly against it — a large dependency tree
      (OmniRoute's is ~1,150 packages) will hang for over an hour and
      may never finish. Stage the install in a scratch folder on
      internal disk, then bulk-copy the finished result onto the drive
      (`rsync -a` or `cp -r`; on Windows, `robocopy /MIR /MT`).

- [ ] **2. Install using ONLY the bundled Node/npm**, never anything
      host-installed:
      ```
      HOME=<drive>/apps/<arch>/home \
      XDG_CONFIG_HOME=<drive>/apps/<arch>/home/.config \
      XDG_DATA_HOME=<drive>/apps/<arch>/home/.local/share \
      XDG_CACHE_HOME=<drive>/apps/<arch>/home/.cache \
      XDG_STATE_HOME=<drive>/apps/<arch>/home/.local/state \
      TMPDIR=<drive>/apps/<arch>/tmp \
      npm_config_prefix=<STAGING>/app \
      npm_config_cache=<drive>/apps/<arch>/npm-cache \
      DATA_DIR=<drive>/apps/<arch>/data \
      OMNIROUTE_SKIP_POSTINSTALL=1 \
        <bundled node> <bundled npm-cli.js> install omniroute opencode-ai --prefix <STAGING>/app
      ```
      **Do NOT set `npm_config_bin_links=false` here.** exFAT can't
      hold symlinks, which is why the *final* copy needs bin-links
      off — but setting it during staging breaks `better-sqlite3`'s
      own `prebuild-install` step (it can't resolve itself without a
      bin-links shim), silently falls back to a `node-gyp` compile,
      fails that too without a build toolchain, and npm drops it as a
      failed *optional* dependency with no error on the overall
      install. The symptom only shows up later, at runtime, as the
      gateway's entire API 500ing (see step 3).

- [ ] **3. Verify `better-sqlite3` actually got a native binary** —
      this is the step that silently failed the first time around:
      ```
      find <STAGING>/app/node_modules/better-sqlite3 -iname "*.node"
      ```
      If nothing is found, check the install log for a
      `prebuild-install` / `node-gyp` failure and fix that *before*
      proceeding. Do not continue on the pure-JS `sql.js` fallback —
      it cannot reliably open even a modest real database (confirmed:
      it throws "out of memory" trying to load an ~1.7MB, 107-table
      DB into WASM linear memory, and raising `NODE_OPTIONS
      --max-old-space-size` does not fix it — that ceiling isn't the
      V8 heap the error message implies).

- [ ] **4. Verify the staged install works standalone, as a real
      server, before copying anywhere:**
      ```
      <bundled node> <staging>/app/node_modules/omniroute/bin/omniroute.mjs --version
      <staging>/app/node_modules/opencode-ai/bin/opencode --version
      ```
      opencode-ai ships as a **compiled binary**, not a `.js` file —
      on Windows it installed as `bin/opencode.exe`; on Mac/Linux it
      will likely be `bin/opencode` with no extension. Check
      `node_modules/opencode-ai/package.json`'s `"bin"` field to
      confirm the exact path, and update `OPENCODE_ENTRY` near the
      bottom of `launch-mac.command` / `launch-linux.sh` if it
      differs. Then actually start the gateway (not just `--version`)
      and `curl /v1/models` — confirm `HTTP 200`, and grep its log for
      "out of memory" (should be zero hits) before copying anything
      onto the drive.

- [ ] **5. Bulk-copy the staged `app/` folder onto
      `apps/<arch>/app/`** on the drive, then delete the staging
      folder.

- [ ] **6. Re-run the same standalone verification directly from the
      drive copy** (not the staging copy) to confirm the final
      artifact actually works from where it'll really run.

- [ ] **7. Seed `apps/<arch>/data/.env` with fresh secrets** — do not
      copy another arch's real `.env`. Use `.env.example` in this repo
      as the template; generate fresh values with the commands it
      documents.

- [ ] **8. Confirm `OPENCODE_CONFIG_DIR`** in the launcher points at
      `apps/<arch>/home/.config/opencode`, and seed that folder's
      `opencode.json` from this repo's template, pointed at
      `http://127.0.0.1:20128/v1`.

- [ ] **9. Install each custom provider's SDK package directly** —
      small, no staging needed. opencode resolves the npm package
      named in a custom provider's `"npm"` config field *dynamically*,
      the first time that provider is actually used — it is not part
      of opencode's own base install:
      ```
      cd apps/<arch>/home/.config/opencode
      <bundled node> <node dir>/node_modules/npm/bin/npm-cli.js install @ai-sdk/openai-compatible --save
      ```
      Then confirm `opencode models` lists your configured
      `omniroute/<model-id>` entry (proves the provider config
      resolves) before trying a real chat in the TUI.

- [ ] **10. Run the same zero-bleed check used for Windows**: snapshot
      `~/.config`, `~/.local/share`, `~/.npmrc`, `~/.cache` on the real
      host (not the drive's redirected paths) before and after a full
      launch, and confirm no new or changed files. This is the whole
      point of the isolation — verify it actually holds on this
      platform too, don't just assume it carries over from Windows.
