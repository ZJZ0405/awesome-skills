# Repository guide (for agents and humans)

This repository is a **portable collection of Agent Skills** plus a POSIX
installer that copies them into the skill directories of ~80 coding agents.
`installer/` holds an optional Python port of the installer architecture; it
never replaces or slows down the shell path.

## Layout

- `skills/<name>/SKILL.md` — one skill per folder. This is the only content that
  gets installed.
- `vendor/<name>/` — complete upstream source checkouts that keep their own
  installation flow. The installer ignores them; `scripts/pack.sh` includes them.
  Provenance lives in `vendor/sources.json`, not in the skills catalog.
- `shell/bash/` — optional bash environment setup behind `awesome-skills bash`.
  It is separate from skill installation, defaults to a VS Code-safe core, and
  supports `--config-only`/`--dry-run` plus `--offline` for a local payload.
  `scripts/fetch-bash-offline.sh` builds the per-architecture payload.
- `extras/` — optional standalone tools behind `awesome-skills extras`:
  rtk/worktrunk binaries plus OpenResearch and who-ate-my-flops staging from
  `vendor/`. `scripts/fetch-extras.sh` builds the binary payload;
  `--with-extras` wires extras into a normal skill install.
- `upstreams.json` — reviewed upstream whitelist; `upstreams.lock.json` — resolved
  commits and per-file SHA-256. Vendored skills are read-only; edit the config and
  re-run the sync, not the copy under `skills/`.
- `lib/agents.tsv` — the single source of truth for tool aliases and paths.
  Columns: `alias`, `project`, `global`, `detect` (`;`-separated, `cmd:` prefix
  means "binary on PATH").
- `bin/awesome-skills` — installer CLI. POSIX sh. Do not add Bash 4 features.
- `installer/` — optional Python installer (3.9+, stdlib only): registry from
  `lib/agents.tsv`, shared hub, state manifest, drift checks, and a clack-style TTY guide.
  Launcher: `installer/bin/awesome-skills-py`. Design: `docs/python-installer.md`.
- `scripts/` — maintainer tooling. Python 3 standard library only, plus small
  POSIX shell helpers (`pack.sh`, `fetch-bash-offline.sh`, `fetch-extras.sh`).
- `tests/test-install.sh` — installer regression tests; runs against a temp HOME.
- `tests/test-bash-env.sh` — bash environment tests; temp HOME, config-only/offline.
- `tests/test-extras.sh` — extras tests; fake payload, temp HOME, offline.
- `installer/tests/test_core.py` — Python installer tests; temp HOME + fixture repo.
- `tests/test_sync.py` — upstream sync tests; local `file://` git fixtures, offline.

## Commands

```sh
sh tests/test-install.sh          # full installer test suite
sh tests/test-bash-env.sh         # optional bash environment tests (offline)
sh tests/test-extras.sh           # optional extras tests (offline)
PYTHONPATH=installer/src python3 -m unittest discover -s installer/tests  # Python installer
python3 tests/test_sync.py        # upstream sync tests
python3 scripts/validate.py       # frontmatter, links, hygiene
python3 scripts/catalog.py        # regenerate README table + catalog.json + docs/tools.md
python3 scripts/catalog.py --check
python3 scripts/sync_upstreams.py --dry-run  # upstream plan, writes nothing
python3 scripts/sync_upstreams.py --check    # is upstream HEAD newer than the lock?
./scripts/pack.sh                 # build the offline bundle
sh scripts/fetch-bash-offline.sh --all  # build bash payloads (network)
sh scripts/fetch-extras.sh --all        # build rtk/worktrunk payloads (network)
sh -n bin/awesome-skills          # syntax check
```

Run `sh tests/test-install.sh` after any change to `bin/awesome-skills`,
`lib/agents.tsv`, or `install.sh`. Run `sh tests/test-bash-env.sh` after touching
`shell/bash/`. Run `sh tests/test-extras.sh` after touching `extras/` or the
extras CLI. Run the Python installer tests after touching `installer/` or
`lib/agents.tsv`. Run `python3 tests/test_sync.py` after touching
`scripts/sync_upstreams.py`, `upstreams.json`, or the lock format.

## Conventions

- **Skill installer must stay dependency-free**: no Node, no Python, no network,
  no `bash`-only syntax on the install path. It must run on an air-gapped
  macOS/Linux machine. This applies to `install`, `uninstall`, `list`, `doctor`,
  and `tools` in `bin/awesome-skills`, plus `install.sh`; `installer/` is the
  optional Python 3.9+ stdlib port and must never be required by them. The
  opt-in `awesome-skills bash` command lives in `shell/bash/`; its normal mode
  and `scripts/fetch-bash-offline.sh` may use the network. `extras/` likewise
  installs rtk/worktrunk from a checksummed local payload; only OpenResearch
  `--build` may use the network. Keep `--offline`/`--config-only` and normal
  extras installs truly network-free, and keep payload checksums mandatory.
- **Shared installer behaviour**: keep `installer/` compatible with
  `lib/agents.tsv`, the hub layout, and the shell installer's
  `manifest.tsv`/marker conventions. Destructive changes need tests in both
  suites when they touch shared paths.
- **Never delete unowned paths.** New destructive behaviour needs a test.
- **Skills are portable**: frontmatter limited to `name`, `description`,
  `license`, `allowed-tools`, `metadata`, `version`. Avoid agent-specific keys
  in bundled skills.
- **Name = folder**, lowercase with single hyphens, max 64 chars.
- **Description** says when to use the skill, not just what it is; max 1024 chars.
- Keep `SKILL.md` under ~500 lines. Move detail into `references/` and load it
  explicitly.
- Every bundled skill needs a `license` and, if third-party, provenance in
  `sources.json`. The sync script only accepts the licenses listed in
  [docs/upstreams.md](docs/upstreams.md).

## Adding a skill

Original skill:

```sh
cp -R templates/skill skills/my-skill
# edit skills/my-skill/SKILL.md
python3 scripts/validate.py
python3 scripts/catalog.py
sh tests/test-install.sh
```

Reviewed third-party skill: add the repository to `upstreams.json`, put the skill
in its `include` list, then run `python3 scripts/sync_upstreams.py --upstream
<id>`. It writes `skills/<name>/`, `upstreams.lock.json` and `sources.json`.
Never edit a vendored skill by hand — copy it to a new name and remove it from
`include` if you need a local variant. For a one-line behaviour change, add a
unified diff under `patches/<skill>/` instead; the sync applies it before hashing,
so the lock stays consistent and drift is not reported.

Do not commit generated `dist/` output or local `.agents/` installs.
