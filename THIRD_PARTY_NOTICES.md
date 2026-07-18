# Third-Party Notices

This repository does not vendor or redistribute the source code of
either project below — `setup.cmd` (and the planned Mac/Linux
equivalents) fetch both fresh from the npm registry at install time.
These notices are included for transparency regardless, since this
project's entire purpose is to wire the two together.

Neither project's maintainers are affiliated with this repository, and
this repository is not an official or endorsed distribution channel
for either.

---

## OmniRoute

- Repository: https://github.com/diegosouzapw/OmniRoute
- License: MIT
- License text verified directly from the upstream repository's
  `LICENSE` file (not assumed) on 2026-07-16.

```
MIT License

Copyright (c) 2026 diegosouzapw

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## opencode (npm package `opencode-ai`)

- Repository: https://github.com/anomalyco/opencode
  (previously `sst/opencode` — the project moved orgs; this repo is
  the current canonical location as of this writing)
- Package: https://www.npmjs.com/package/opencode-ai
- License: MIT
- License text verified directly from the upstream repository's
  `LICENSE` file on its `dev` default branch (not assumed) on
  2026-07-16.

```
MIT License

Copyright (c) 2025 opencode

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## Transitive dependencies

Both projects pull in their own dependency trees (OmniRoute alone
resolves to roughly 1,150 packages) under a mix of licenses, none of
which are vendored here either — they're installed fresh by each
project's own `npm install` at setup time, under their own respective
licenses. Consult each project's own `package.json`/lockfile if you
need a full transitive license inventory.
