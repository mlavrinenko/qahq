# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.11.0] - 2026-12-17

### Updated

- `mindtape` c08a1abf4 → d85ebb86f.
- `mmz` 1cb9d66ec → v0.16.0.

## [0.10.0] - 2026-11-28

### Changed

- The first-party tool inputs share one `naersk` and `flake-utils` where
  their pins already agree, so a consumer's copy of `flake.lock` drops from
  54 to 33 nodes. `canibump.toml`'s `nix-sparse-lock-files` tracks the Nix
  fix that would remove the workaround.
- `jscpd` comes from upstream again, so the fork is gone. `canibump.toml`
  drops its `jscpd-fork` and `jscpd-fork-classes` blockers;
  `nix-sparse-lock-files` is the only one left.

### Updated

- `canibump` 087275b0d → 023888b4d.
- `ejectest` v0.5.0 → 0751574e4.
- `jscpd` v5.4.1-nix.2 → v5.4.3, upstream's own tag. Its #1272 builds the
  flake again: `buildDepsOnly` keeps the workspace's `paste` shim, and the
  source is the whole `rust/` folder, so the files the crates include at
  compile time are there. The fork's json `classes`, `--new-only` and
  `--merge-baseline` have no upstream release, so they go with it. A re-lock
  takes upstream's own `fenix` pin, which warns on the deprecated
  `stdenv.isLinux`, so `nix flake update jscpd/fenix` puts a current one back.
- `linecop` v0.8.0 → v0.9.1. Config v1 replaces the old shape with no
  migration: `limits` becomes `default` plus `restrictions` and `rules`,
  `overrides` entries become a `groups` selector and a `rules` entry, and
  `comment`/`comments` become `comment-block`/`comment-lines`. `explain`
  prints the caps a file resolves to, `--top N` ranks the files with the
  least headroom, and `--limit`/`--ignore` append rules from the CLI. Every
  cap takes a per-measure `message`, `scopes.<name>` defines a custom
  measure, and an omitted `version` defaults to 1. The repo also ships a
  composite GitHub Action that installs the matching binary and annotates
  the report.
- `mindtape` v0.3.1 → c08a1abf4, 145 commits past v0.6.0. Discovery asks Git
  which files are tasks, `[[on.add]]` fills a new task and picks its
  directory, `mt config show --resolved` prints the config `mt` uses, and
  `mt explain` retires in its favour. The `mindtape:tasks` pack refuses an
  `AS-IS` that opens with anything but one plain line carrying the essence,
  and `just lint repeats` gates short repeats on jscpd's own baseline. The
  task files keep importing `@local/mindtape:0.3.0`, which the release still
  ships.
- `mmz` v0.12.1 → 1cb9d66ec.
- `outdatty` v0.9.0 → 0d54ea93b.

## [0.9.0] - 2026-10-29

### Added

- `mindtape` v0.3.1, the file-based task tracker. Its `mt` binary checks tasks and
  commit messages, so a dev shell takes it beside the other gates. Its dev
  shell's inputs stay out of this flake's lock.

### Updated

- `cargo-crap` 0.2.2 → 0.3.1, the version Mindtape's CRAP gate runs.
- `jscpd` v5.4.1-nix.1 → v5.4.1-nix.2, a fork tag that adds three things on
  top of the flake fixes. The json report joins the pairs of one block into
  `classes`, every copy listed once. `--new-only` leaves the clones a
  baseline accepts out of the report. `--merge-baseline %O %A %B` is a git
  merge driver for the baseline file that never conflicts.

## [0.8.0] - 2026-10-19

### Updated

- `outdatty` v0.8.0 → v0.9.0. A manifest takes a `root:` key, the directory
  its paths and lock keys resolve from, and discovery also finds
  `.config/outdatty.yaml`, so a pair kept in `.config/` with `root: ..`
  behaves as one at the repo root.
- `linecop` v0.7.0 → v0.8.0. A config takes a `root` key, the directory it
  describes, and discovery finds `.config/linecop.yaml` after
  `.linecop.yaml`, so a config kept in `.config/` with `root: ..` gives the
  verdict of one at the top.
- `canibump` v0.1.0 → v0.2.0. `[scan]` lists issue and PR links no blocker
  names, and a `canibump:<id>` comment marks where a blocker's workaround
  sits. A blocker id takes only ASCII letters, digits, `_` and `-`.
- `mmz` v0.12.0 → v0.12.1. `mmz --import` prints one summary line instead of
  one per record, and the hint after a failing `--is-fresh` names a rule that
  exists.

## [0.7.0] - 2026-10-17

### Added

- `canibump` v0.1.0, first-party. It reads a `canibump.toml` of workarounds
  waiting on upstream and says which ones you can drop.

### Changed

- `flake.nix` splits tools into `firstParty` and `thirdParty`. The first-party
  names are exported as `lib.firstParty`, and `just bump` and
  `just changelog` read them from there.
- The first-party inputs' own `qahq` input follows this flake, which takes
  `flake.lock` from 672 nodes down to 45.
- `nix flake check` (so `just check` and CI) lints the Nix with deadnix,
  statix and nixfmt. Every input is named in `outputs`, so one nothing uses
  fails the gate.

### Removed

- The `nixConfig` block. Nix ignores it on an input, and it printed
  `Using saved setting` on every command here. The README shows the
  `nix.settings` that trust the cache.
- The unused `naersk` input, and the root `fenix` input. jscpd's `fenix` is
  now overridden in place.

### Updated

- `outdatty` v0.7.0 → v0.8.0. `check` fails on a lock group the manifest no
  longer declares, and `check --format quiet` names the failing groups on
  stderr.
- `jscpd` v5.0.15 → v5.4.1, from the fork tag `v5.4.1-nix.1`, since upstream's
  flake fails to build v5.4.1. New are `--ignore-identifiers` and
  `--ignore-literals` (renamed copies), `--similarity` (near-miss functions),
  and `--baseline` with `--fail-on-new-clones` (gate only on new clones).

## [0.6.0] - 2026-10-11

### Updated

- `mmz` v0.10.0 → v0.12.0. A rule can take a `ttl`, after which its verdict
  expires and the command runs again. `mmz --import <dir>` copies cache records
  in from another checkout of the same repo, such as the worktree being landed;
  a record whose inputs differ still reads stale.
- `outdatty` v0.5.0 → v0.7.0. `check` fails a group whose dependents glob
  matches a file the lock holds no hash for, and a plain `check` lists only the
  failing groups.
- `ejectest` rev `564aac9` → v0.5.0.

### Fixed

- Evaluating `jscpd` no longer warns that `stdenv.isDarwin` and
  `stdenv.isLinux` are deprecated: it comes from a fork carrying the one-line
  upstream fix, and follows a current `fenix`.

## [0.5.0] - 2026-10-03

### Updated

- `linecop` v0.4.0 → v0.7.0. Breaking for configs: override patterns are now
  `.gitignore` lines read from the config file's directory, so `*` no longer
  crosses `/` and a pattern without a slash matches at any depth; `**/` and
  `./` workarounds still work. The config is found up to the repository root,
  so running inside a subdirectory uses the repo's config. Operational errors
  exit 2, violations 1. Overrides take `max_bytes`.
- `outdatty` v0.4.0 → v0.5.0.

## [0.4.0] - 2026-08-24

### Changed

- First-party tools re-pinned from their own flakes (tool bumps below verified
  via `nix run .#<tool> -- --version`; the `default` bundle and devShell now
  carry the new binaries).
- `check` builds the full tool bundle (`.#default`) after flake evaluation, so
  CI catches a broken aggregation, not just per-tool builds.
- New `changelog` recipe: `just changelog` diffs `flake.lock` between the last
  release tag and the working tree and prints first-party tool-bump bullets. It
  reads the revisions via `.nodes.root.inputs.<tool>` — flake.lock dedupes
  shared nodes, so an input name is not necessarily its node name.

### Added

- `just bump` / `just bump-all` recipes that refresh inputs and commit the
  renewed `flake.lock`.

### Fixed

- `bump` passes `--tarball-ttl 0` so a stale nix cache entry cannot pin a tool
  to an old revision.

### Updated

- `mmz` v0.3.0 → v0.10.0 (rev `1b4593cf`).
- `linecop` v0.3.0 → v0.4.0.
- `outdatty` v0.3.0 → v0.4.0.
- `ejectest` → latest main (rev `564aac9`).
- `jscpd` pin advanced to `v5.0.15`.

## [0.3.0] - 2026-07-05

### Changed

- `jscpd` no longer vendored via `naersk` `singleStep` from the crates.io
  publish. It now ships its own flake (`crane` + `fenix`, `nixpkgs.follows`
  wired clean); qahq consumes it as an input pinned to `v5.0.11` instead.
  Verified: `nix flake check` green, `default` bundle carries the binary,
  clone detection confirmed on a real tree.
- Collapsed the first-party/third-party tool split into one `flakeTools`
  set — every tool consumed from its own flake belongs there regardless of
  authorship. `cargo-crap` stays vendored in `pkgs/` (no upstream flake).

## [0.2.0] - 2026-07-03

### Added

- Enable the Cachix binary cache: uncomment `nixConfig` with the real
  `qahq.cachix.org` public key now that `CACHIX_AUTH_TOKEN` is wired in CI.
  Verified end-to-end (a forced clean rebuild pushed every tool with no auth
  errors, and the pushed narinfos are independently fetchable).
- `Justfile` (`check`/`build`/`run` wrapping the nix commands) and `just` in
  `devShells.default`.

## [0.1.0] - 2026-07-03

### Added

- Initial release. One flake packaging the shared QA/lint CLI tools.
- Third-party tools vendored from crates.io as portable `pkgs/*.nix`
  derivations: `cargo-crap` (`rustPlatform`), `jscpd` (`naersk` `singleStep`).
- First-party tools re-exported from their own flakes, pinned together:
  `ejectest`, `linecop`, `outdatty`, `mmz`.
- Outputs: `packages.<system>.<tool>`, a `default` `buildEnv` bundle with every
  tool on PATH, `devShells.default`, and `overlays.default` (`pkgs.qahq.<tool>`).
- CI builds the whole stack and pushes to a Cachix binary cache (skipped until
  `CACHIX_AUTH_TOKEN` is set).

[Unreleased]: https://github.com/mlavrinenko/qahq/compare/v0.11.0...HEAD
[0.11.0]: https://github.com/mlavrinenko/qahq/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/mlavrinenko/qahq/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/mlavrinenko/qahq/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/mlavrinenko/qahq/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/mlavrinenko/qahq/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/mlavrinenko/qahq/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/mlavrinenko/qahq/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/mlavrinenko/qahq/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/mlavrinenko/qahq/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/mlavrinenko/qahq/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/mlavrinenko/qahq/releases/tag/v0.1.0
