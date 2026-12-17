set quiet := true

# List available recipes
default:
    @just --list

# Evaluate flake outputs and compile every tool (the same sequence CI runs)
check:
    nix flake check --print-build-logs
    nix build .#default --print-build-logs

# Build one tool (defaults to the bundle)
build TOOL='default':
    nix build .#{{ TOOL }} --print-build-logs

# Smoke-test a tool binary
run TOOL *ARGS:
    nix run .#{{ TOOL }} -- {{ ARGS }}

# Bump the first-party tool inputs, check, and commit flake.lock
bump: && (_commit-lock "chore: bump first-party tool inputs")
    nix flake update --tarball-ttl 0 $(just _first-party)

# Bump every input (nixpkgs, naersk, ...), check, and commit flake.lock
bump-all: && (_commit-lock "chore: bump flake inputs")
    nix flake update --tarball-ttl 0

# Say which upstream fix in canibump.toml landed, so its workaround can go.
# A non-zero exit is the answer (9: a workaround can go), not a failure.
[no-exit-message]
canibump *ARGS:
    canibump --refresh {{ ARGS }}

# Emit CHANGELOG bullets for first-party tool-input changes vs a git base (default: last release tag)
changelog BASE='':
    #!/usr/bin/env bash
    set -eo pipefail

    BASE="${BASE:-$(git describe --tags --abbrev=0)}"

    rev_at() { # $1 = git ref (or '-' for the worktree lock), $2 = tool
      local ref="$1" tool="$2"
      if [ "$ref" = '-' ]; then
        jq -r --arg t "$tool" '.nodes[.nodes.root.inputs[$t]].locked.rev' flake.lock
      else
        git show "$ref:flake.lock" | jq -r --arg t "$tool" '.nodes[.nodes.root.inputs[$t]].locked.rev'
      fi
    }

    tag_at() { # $1 = tool, $2 = rev -> its tag name (drops ^{}), or empty if untagged
      local tool="$1" rev="$2"
      git ls-remote --tags "https://github.com/mlavrinenko/$tool.git" 2>/dev/null \
        | awk -v rev="$rev" '$1 == rev { sub("refs/tags/", "", $2); sub(/\^{\}/, "", $2); print $2; exit }'
    }

    hit=0
    for tool in $(just _first-party); do
      old=$(rev_at "$BASE" "$tool"); new=$(rev_at '-' "$tool")
      [ "$old" = "$new" ] && continue
      ot=$(tag_at "$tool" "$old"); nt=$(tag_at "$tool" "$new")
      old_label=${ot:-${old:0:9}}; new_label=${nt:-${new:0:9}}
      printf -- '- `%s` %s → %s.\n' "$tool" "$old_label" "$new_label"
      hit=1
    done
    if [ "$hit" = 0 ]; then
      echo "no first-party tool-input changes since $BASE"
    fi

# Cut a release: fill CHANGELOG from first-party tool bumps if Unreleased is
# empty, commit, push main, wait for CI, tag, and wait for the Release workflow.
# With no VERSION, bumps the minor part of the last tag (0.10.0 -> 0.11.0).
[no-exit-message]
release VERSION='' *FLAGS:
    #!/usr/bin/env bash
    set -euo pipefail
    version='{{ VERSION }}'
    flags=({{ FLAGS }})
    if [[ "$version" == -* ]]; then
      flags=("$version" ${flags[@]+"${flags[@]}"})
      version=''
    fi
    dry_run=false
    for arg in ${flags[@]+"${flags[@]}"}; do
      case "$arg" in
        --dry-run) dry_run=true ;;
        *) echo "error: unknown argument '$arg'" >&2
           echo "hint: just release [VERSION] [--dry-run]" >&2
           exit 1 ;;
      esac
    done

    fail() {
      echo "error: $1" >&2
      shift
      for h in "$@"; do echo "hint: $h" >&2; done
      exit 1
    }

    for tool in git gh jq nix just; do
      command -v "$tool" >/dev/null || fail "'$tool' is not on PATH" "run inside the dev shell"
    done
    gh auth status >/dev/null 2>&1 || fail "gh is not logged in" "gh auth login"

    [ -z "$(git status --porcelain)" ] \
      || fail "the working tree has uncommitted changes" "commit or discard them, then re-run"
    branch=$(git symbolic-ref --short -q HEAD || true)
    [ "$branch" = main ] || fail "HEAD is on '${branch:-a detached commit}', not main" "git switch main"
    git fetch --quiet origin main || fail "can't fetch 'origin main'" "check the network and the origin remote"
    git merge-base --is-ancestor origin/main HEAD \
      || fail "origin/main has commits that main lacks" "git pull --ff-only origin main, then re-run"

    prev=$(git describe --tags --abbrev=0) \
      || fail "no release tag found" "tags mark releases; cannot pick the next version"
    if [ -z "$version" ]; then
      prev_version=${prev#v}
      IFS=. read -r major minor patch <<< "$prev_version"
      version="$major.$((minor + 1)).0"
    fi
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] \
      || fail "'$version' is not a semver version" "give it without the v: just release 1.2.3"
    tag="v$version"
    if [ "$tag" = "$prev" ] \
        || git rev-parse -q --verify "refs/tags/$tag" >/dev/null \
        || git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
      fail "'$tag' already exists" "tags never move; choose a new version or delete a mistaken local tag"
    fi

    today=$(date +%F)
    slug=$(gh repo view --json nameWithOwner --jq .nameWithOwner) \
      || fail "can't read the GitHub repository slug" "check gh auth status"

    already=false
    if grep -Eq "^## \[${version//./\.}\] - [0-9]{4}-[0-9]{2}-[0-9]{2}$" CHANGELOG.md; then
      already=true
    fi

    if ! $already; then
      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      if awk '
          /^## \[Unreleased\]/ { in_section = 1; next }
          in_section && /^## \[/ { exit }
          in_section && /^- / { found = 1 }
          END { exit !found }
        ' CHANGELOG.md; then
        : > "$tmp/insert"
      else
        just changelog "$prev" > "$tmp/bullets" \
          || fail "could not generate changelog bullets" "run just changelog $prev to see why"
        if grep -q '^- ' "$tmp/bullets"; then
          heading=Updated
        else
          git log --format='- %s' "$prev..HEAD" -- . ':(exclude)CHANGELOG.md' > "$tmp/bullets"
          heading=Changed
        fi
        grep -q '^- ' "$tmp/bullets" \
          || fail "nothing to release since $prev" "CHANGELOG.md has no Unreleased entries and there are no first-party tool bumps" "add a changelog entry, commit it, then re-run"
        {
          echo "### $heading"
          echo
          cat "$tmp/bullets"
        } > "$tmp/insert"
      fi

      awk -v ver="$version" -v date="$today" -v insert="$tmp/insert" '
        BEGIN {
          if (insert != "") {
            while ((getline line < insert) > 0) ins = ins line "\n"
            close(insert)
          }
        }
        /^## \[Unreleased\]/ {
          print
          print ""
          print "## [" ver "] - " date
          print ""
          if (ins != "") printf "%s\n", ins
          skipping = 1
          next
        }
        skipping {
          if ($0 == "") next
          skipping = 0
        }
        { print }
      ' CHANGELOG.md > "$tmp/changelog"

      awk -v ver="$version" -v prev="$prev" -v slug="$slug" '
        /^\[Unreleased\]: / {
          print "[Unreleased]: https://github.com/" slug "/compare/v" ver "...HEAD"
          print "[" ver "]: https://github.com/" slug "/compare/" prev "...v" ver
          next
        }
        { print }
      ' "$tmp/changelog" > "$tmp/changelog.new"
      mv "$tmp/changelog.new" CHANGELOG.md
      grep -Eq "^## \[${version//./\.}\] - $today$" CHANGELOG.md \
        || fail "failed to add the $version section to CHANGELOG.md"
    fi

    if ! just check; then
      if ! $already; then git checkout -- CHANGELOG.md; fi
      fail "just check failed on this tree" "fix what it reports above, then re-run"
    fi
    if $dry_run; then
      if ! $already; then
        git --no-pager diff -- CHANGELOG.md
        git checkout -- CHANGELOG.md
      fi
      echo "dry run: every check passed"
      echo "would commit CHANGELOG.md, push main, wait for ci.yml, then tag and push '$tag'"
      exit 0
    fi

    if ! $already; then
      git add CHANGELOG.md
      git commit --quiet -m "docs: release $version"
    fi
    head=$(git rev-parse HEAD)
    short=$(git rev-parse --short HEAD)
    ahead=$(git rev-list --count origin/main..HEAD)
    if [ "$ahead" -gt 0 ]; then
      git push --quiet origin "$head:refs/heads/main" \
        || fail "origin rejected the push of main" "git pull --ff-only origin main, then re-run"
      echo "pushed main '$short'"
    fi

    run=""
    deadline=$((SECONDS + 300))
    while :; do
      run=$(gh run list --commit "$head" --workflow ci.yml --limit 1 \
        --json databaseId --jq '.[0].databaseId // empty') \
        || fail "can't list ci.yml runs for '$short'" "check gh auth status and that .github/workflows/ci.yml exists"
      [ -n "$run" ] && break
      [ "$SECONDS" -lt "$deadline" ] \
        || fail "no ci.yml run showed up for '$short' in 5 minutes, so '$tag' was not made" "main is pushed; once ci.yml is green on it, re-run just release $version"
      sleep 5
    done
    echo "waiting for ci.yml run '$run' on '$short'"
    if ! gh run watch "$run" --exit-status --compact --interval 15 >/dev/null; then
      conclusion=$(gh run view "$run" --json conclusion --jq .conclusion 2>/dev/null || true)
      fail "ci.yml ended '${conclusion:-unknown}' on '$short', so '$tag' was not made" \
        "see why: gh run view $run --log-failed" \
        "fix main and re-run just release $version, or retry a flake with: gh run rerun $run --failed"
    fi

    git tag -a "$tag" -m "$tag" "$head"
    git push --quiet origin "refs/tags/$tag" \
      || { git tag -d "$tag" >/dev/null; fail "origin rejected the push of '$tag'" "re-run just release $version"; }
    echo "pushed tag '$tag'"

    run=""
    deadline=$((SECONDS + 120))
    while :; do
      run=$(gh run list --commit "$head" --workflow release.yml --limit 1 \
        --json databaseId --jq '.[0].databaseId // empty') \
        || fail "can't list release.yml runs for '$tag'" "check gh auth status and that .github/workflows/release.yml exists"
      [ -n "$run" ] && break
      [ "$SECONDS" -lt "$deadline" ] \
        || fail "'$tag' was pushed, but no release.yml run showed up" "check: gh run list --workflow release.yml"
      sleep 3
    done
    echo "waiting for release.yml run '$run' on '$tag'"
    if ! gh run watch "$run" --exit-status --compact --interval 5 >/dev/null; then
      conclusion=$(gh run view "$run" --json conclusion --jq .conclusion 2>/dev/null || true)
      fail "release.yml ended '${conclusion:-unknown}' for '$tag'" \
        "the tag is pushed; see why: gh run view $run --log-failed" \
        "finish it without re-tagging: gh run rerun $run --failed"
    fi
    url=$(gh release view "$tag" --json url --jq .url 2>/dev/null || true)
    echo "released $tag${url:+: $url}"

[private]
_commit-lock MESSAGE:
    just check
    git add flake.lock
    git diff --cached --quiet flake.lock && echo "flake.lock already up to date" || git commit -m "{{ MESSAGE }}"

# First-party tool names, from the flake's `lib.firstParty`
[private]
_first-party:
    nix eval --raw .#lib.firstParty --apply 'builtins.concatStringsSep " "'
