# AGENTS.md

qahq packages shared QA/lint CLI tools and re-exports them for the sibling Rust
projects. It is a Nix flake, not a Rust crate — no Cargo, no `src/`.

## Layout

- `flake.nix` — inputs, per-system `packages`/`devShells`, `overlays.default`.
- `pkgs/<tool>.nix` — one portable `callPackage` derivation per vendored
  third-party tool. Keep these nixpkgs-style so they stay upstream-ready.
- `.github/workflows/ci.yml` — `nix flake check` + build all + Cachix push.
- `Justfile` — see and use it. Add any repeatable and regular operations there.

## Rules

- Nix flake commands only see git-tracked files. `git add` new `pkgs/*.nix`
  before `nix build`/`nix flake check`, or they are invisible.
- Never re-vendor a tool that already ships a flake. Consume it as an input
  (with `inputs.nixpkgs.follows = "nixpkgs"`) and list it in `firstParty` (ours)
  or `thirdParty`, regardless of who authored it. Only crates.io tools with no
  upstream flake get a vendored `pkgs/<tool>.nix`.
- A first-party input with its own `qahq` input sets `inputs.qahq.follows = ""`.
  Without it, the lock nests a copy of qahq per tool per release.
- Name every input in the `outputs` pattern, never `...`. `checks.lint`
  (deadnix, statix, nixfmt) then fails on an input nothing uses. Fix what it
  reports, never silence it.
- Do not pin `RUSTC_WRAPPER`/sccache here. Host `kache` handles caching and
  never reaches the build sandbox.
- Every tool must land in the `tools` set so it flows into `default`, the
  devShell, and the overlay.

## Validate

```sh
just check             # lints the Nix, builds every tool, the bundle, devShell
just build <tool>      # one tool (defaults to the bundle)
just run <tool> ...    # smoke-test a binary
just bump              # refresh the first-party tool inputs, check, commit the lock
just bump-all          # same for every input (nixpkgs, fenix, ...)
just release           # changelog, release commit, CI gate, tag, GitHub Release
just release 0.12.3    # same, with an explicit version (default: next minor)
```

Input bumps need no tag: consumers track `main`. Tags mark changelog
releases only. `jscpd` is URL-pinned to an upstream tag — bump it by editing
`flake.nix`, not the lock. Then run `nix flake update jscpd/fenix`:
re-locking jscpd takes the old fenix from its own lock, which warns on
`stdenv.isLinux`.

## Commits

Conventional Commits, matching the sibling repos (`mmz`, `linecop`, …). No
`Refs:` footer — the family does not use one. Release commit bumps the tag.
Author `Maxim Lavrinenko <maxim@lavrinenko.xyz>`.
