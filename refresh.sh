#!/usr/bin/env bash
# Apply the approved main branch. Preserve local changes and unknown skills.
set -euo pipefail
export LC_ALL=C GIT_TERMINAL_PROMPT=0
# shellcheck source=verify.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/verify.sh"
open_pack

if [[ -n "$verified" ]]; then
  extract_skills "$verified" "$work/current"
  verify_trees "$work/current"
else
  for root in "${roots[@]}"; do
    manifest="$root/.skillshare-manifest.json"
    if [[ -e "$manifest" ]] && ! jq -e '.managed == {}' "$manifest" >/dev/null; then
      die "Existing Skillshare installation in $root. Review ownership before migration."
    fi
  done
fi

timeout 30s git --git-dir="$repo" fetch -q --no-tags origin refs/heads/main ||
  die 'Cannot fetch main. Local skills were left unchanged.'
next=$(source_git rev-parse --verify 'FETCH_HEAD^{commit}')
if [[ "$next" == "$verified" ]]; then
  if [[ ${VM_AGENTS_BOOTSTRAP:-} == 1 ]]; then superpowers_hook "$work/current" install; fi
  superpowers_hook "$work/current" check
  report_verified "$work/current" "$verified"
  exit 0
fi
if [[ -n "$verified" ]]; then
  source_git merge-base --is-ancestor "$verified" "$next" ||
    die 'Upstream history diverged. Publish a Git revert to roll back.'
fi

extract_skills "$next" "$work/new"
if [[ ! -s "$work/new/names" ]]; then
  [[ -z "$verified" ]] || die 'Refusing to remove every managed skill.'
  printf 'Waiting for the first skills/<name>/SKILL.md on main. No skills installed.\n' >&2
  exit 0
fi

while IFS= read -r name; do
  if [[ -n "$verified" ]] && grep -Fxq -- "$name" "$work/current/names"; then
    continue
  fi
  for root in "${roots[@]}"; do
    [[ ! -e "$root/$name" && ! -L "$root/$name" ]] || die "Unmanaged collision: $root/$name"
  done
done < "$work/new/names"

# Keep the user's Skillshare settings separate. Only these three targets are managed.
export SKILLSHARE_CONFIG="$work/config.yaml"
sync_copies() {
  local i provider
  for i in "${!providers[@]}"; do
    provider=${providers[i]}
    jq -n --arg src "$work/new/$provider/skills" --arg agent "$provider" --arg root "${roots[i]}" '
      {sources:{skills:$src}, mode:"copy", targets:{($agent):{skills:{path:$root}}}}
    ' > "$SKILLSHARE_CONFIG"
    "$state/bin/skillshare" sync --global --quiet </dev/null
  done
}

# Catch skipped files, name rewrites and skill filters before updating live copies.
stage_release() {
  local -a roots=("$work"/stage/{codex,claude,antigravity})
  sync_copies >/dev/null
  verify_trees "$work/new"
}
cd "$work"
stage_release
superpowers_hook "$work/new" preflight
sync_copies

# Skillshare's checksum misses changes to executable bits alone. Only reconcile
# modes on identical, regular files from a previously verified installation.
if [[ -n "$verified" ]]; then
  for i in "${!providers[@]}"; do
    files="$work/new/${providers[i]}/skills"
    while IFS= read -r -d '' src; do
      dst="${roots[i]}/${src#"$files/"}"
      if [[ -x "$src" && ! -x "$dst" ]] || [[ ! -x "$src" && -x "$dst" ]]; then
        [[ -f "$dst" && $(realpath -- "$dst") == "$dst" ]] || die "Unexpected path: $dst"
        cmp -s "$src" "$dst" || die "Unexpected file contents: $dst"
        chmod --reference="$src" "$dst"
      fi
    done < <(find "$files" -type f -print0)
  done
fi
verify_trees "$work/new"
if [[ -n "$verified" ]]; then
  while IFS= read -r name; do
    for root in "${roots[@]}"; do
      [[ ! -e "$root/$name" && ! -L "$root/$name" ]] || die "Stale skill: $root/$name"
    done
  done < <(comm -23 "$work/current/names" "$work/new/names")
fi
superpowers_hook "$work/new" install
superpowers_hook "$work/new" check
source_git update-ref "$receipt" "$next"
report_verified "$work/new" "$next"
