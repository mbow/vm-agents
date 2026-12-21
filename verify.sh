#!/usr/bin/env bash
# Compare installed files to the last verified Git commit, without network access.
set -euo pipefail

# shellcheck source=superpowers.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/superpowers.sh"

state="$HOME/.local/share/skill-pack"
repo="$state/source.git"
receipt=refs/skill-pack/verified
providers=(codex claude antigravity)
roots=("$HOME/.agents/skills" "$HOME/.claude/skills" "$HOME/.gemini/config/skills")

die() { printf 'skill-pack: %s\n' "$*" >&2; exit 1; }
source_git() { git --git-dir="$repo" "$@"; }

open_pack() {
  [[ -d "$repo" && ! -L "$repo" && ! -L "$state/bin" ]] || die 'Run bootstrap.sh first.'
  # Lock the directory itself so verify and refresh see the same release.
  exec 9<"$state"
  flock -w 90 9 || die 'Another skill-pack operation is still running.'
  local root
  for root in "$state" "${roots[@]}"; do
    [[ $(realpath -m -- "$root") == "$root" ]] || die "Refusing symlinked path: $root"
    [[ ! -L "$root/.skillshare-manifest.json" ]] || die "Symlinked manifest in $root"
  done
  work=$(mktemp -d "$state/run.XXXXXXXX")
  trap 'rm -rf -- "$work"' EXIT
  verified=$(source_git rev-parse --verify -q "$receipt" || true)
}

# Provider-specific releases must declare one matching skill name and version.
skill_field() {
  awk -v key="$2:" 'NR == 1 { next } /^---$/ { exit } $1 == key { print $2; exit }' "$1"
}

# Extract data only. A release never supplies scripts to run on login.
extract_skills() {
  local commit=$1 out=$2 src name provider variant version expected
  mkdir "$out"
  if source_git cat-file -e "$commit:skills" 2>/dev/null; then
    source_git archive "$commit" skills | tar -xm -C "$out"
  fi
  [[ ! -L "$out/skills" ]] || die 'The skills root cannot be a link.'
  [[ -d "$out/skills" ]] || return 0
  [[ -z $(find "$out/skills" -type l -print -quit) ]] || die "Symlink in release $commit"
  extract_superpowers "$commit" "$out"
  for provider in "${providers[@]}"; do mkdir -p "$out/$provider/skills"; done
  # Match hidden entries too. Skillshare can install them.
  shopt -s dotglob nullglob
  for src in "$out/skills"/*; do
    name=${src##*/}
    if [[ -f "$src" && ( "$name" == .gitkeep || "$name" == README.md ) ]]; then
      continue
    fi
    [[ "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ && -d "$src" ]] || die "Invalid skill: $name"
    expected=
    for provider in "${providers[@]}"; do
      variant=$src
      if [[ ! -f "$src/SKILL.md" ]]; then
        variant="$src/$provider"
        [[ -f "$variant/SKILL.md" ]] || die "Missing $provider edition of $name"
        [[ $(skill_field "$variant/SKILL.md" name) == "$name" ]] || die "Wrong name in $variant"
        version=$(skill_field "$variant/SKILL.md" version)
        [[ -n "$version" && "$version" == "${expected:-$version}" ]] ||
          die "Missing or mismatched version of $name for $provider"
        expected=$version
      fi
      cp -a -- "$variant" "$out/$provider/skills/$name"
    done
    printf '%s\n' "$name" >> "$out/names"
  done
  shopt -u dotglob nullglob
}

verify_trees() {
  local release=$1 root name dest manifest failed=0 i
  [[ -s "$release/names" ]] || die 'No skills in this release.'
  for i in "${!roots[@]}"; do
    root=${roots[i]}
    manifest="$root/.skillshare-manifest.json"
    if ! jq -er '.managed | keys[]' "$manifest" > "$work/managed" ||
       ! diff -q "$release/names" "$work/managed" >/dev/null; then
      printf 'Managed skill list differs in %s\n' "$root" >&2
      failed=1
    fi
    while IFS= read -r name; do
      dest="$root/$name"
      if [[ ! -d "$dest" || -L "$dest" ]] ||
         ! git -c core.fileMode=true diff --no-index --quiet --no-ext-diff --no-textconv \
           -- "$release/${providers[i]}/skills/$name" "$dest"; then
        printf 'Missing or modified skill: %s\n' "$dest" >&2
        failed=1
      fi
    done < "$release/names"
  done
  (( failed == 0 )) || die 'Verification failed. Inspect the listed paths before refreshing.'
}

report_verified() {
  local count label=skills
  count=$(wc -l < "$1/names")
  if (( count == 1 )); then label=skill; fi
  printf 'Verified %s %s across Codex, Claude and Antigravity at %s\n' "$count" "$label" "$2"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  export LC_ALL=C
  open_pack
  [[ -n "$verified" ]] || die 'No release has been installed and verified yet.'
  extract_skills "$verified" "$work/current"
  verify_trees "$work/current"
  superpowers_hook "$work/current" check
  report_verified "$work/current" "$verified"
fi
