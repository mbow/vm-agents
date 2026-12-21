#!/usr/bin/env bash
# Set SKILLSHARE_ARCHIVE to the pinned release tarball to run offline.
set -Eeuo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
trap 'echo "Test failed on line $LINENO" >&2; tail -n 10 "$tmp/log" >&2' ERR
touch "$tmp/log"
export HOME="$tmp/home"
unset SKILLS_REPO
mkdir "$HOME"
repo="$tmp/collection"
url="file://$repo"
roots=("$HOME"/{.agents,.claude,.gemini/config}/skills)
clean_env=(env -i "PATH=$PATH")
if [[ -n ${SKILLSHARE_ARCHIVE:-} ]]; then
  clean_env+=("SKILLSHARE_ARCHIVE=$(realpath "$SKILLSHARE_ARCHIVE")")
fi
cd "$tmp"

run() {
  local command=$1
  local -a args=("HOME=$HOME")
  if [[ -n ${SKILLS_REPO:-} ]]; then args+=("SKILLS_REPO=$SKILLS_REPO"); fi
  shift
  "${clean_env[@]}" "${args[@]}" bash "$project/$command.sh" "$@" >"$tmp/log" 2>&1
}
reject() {
  if run "$@"; then
    echo "Unexpected success running $*" >&2
    return 1
  fi
}
skill() {
  local dir="$repo/skills/$1"
  mkdir -p "$dir/scripts"
  printf '%s\n' '---' "name: $1" "description: Test fixture $2" '---' "$2" >"$dir/SKILL.md"
  printf '#!/bin/sh\necho %s\n' "$2" >"$dir/scripts/run"
  chmod +x "$dir/scripts/run"
}
commit() {
  "${clean_env[@]}" git -C "$repo" add -A
  "${clean_env[@]}" git -C "$repo" -c user.name=Test -c user.email=test@example.org commit -qm "$1"
}
check_copies() {
  local root
  for root in "${roots[@]}"; do
    [[ -d "$root/sample" && ! -L "$root/sample" && -x "$root/sample/scripts/run" ]]
    cmp "$repo/skills/sample/SKILL.md" "$root/sample/SKILL.md"
    cmp "$repo/skills/sample/scripts/run" "$root/sample/scripts/run"
  done
}

"${clean_env[@]}" git init -qb main "$repo"
mkdir "$repo/skills"
touch "$repo/skills/.gitkeep"
commit waiting
run bootstrap "$url"
reject verify
skill sample first
skill retired first
commit initial
mkdir -p "${roots[0]}/local-only"
echo private >"${roots[0]}/local-only/notes"
run bootstrap "$url"
SKILLS_REPO="$url" run bootstrap
run refresh
run verify
check_copies
for root in "${roots[@]}"; do [[ -f "$root/retired/SKILL.md" ]]; done

# Check each kind of drift independently, then refuse an update over local edits.
chmod -x "${roots[0]}/sample/scripts/run"
reject verify
chmod +x "${roots[0]}/sample/scripts/run"
mv "${roots[2]}/sample/scripts/run" "$tmp/saved"
reject verify
mv "$tmp/saved" "${roots[2]}/sample/scripts/run"
run verify
echo edited >>"${roots[1]}/sample/SKILL.md"
reject verify
skill sample second
mv "$repo/skills/retired" "$tmp/retired"
commit update
reject refresh
grep -qx edited "${roots[1]}/sample/SKILL.md"
grep -qx first "${roots[0]}/sample/SKILL.md"
cp "${roots[0]}/sample/SKILL.md" "${roots[1]}/sample/SKILL.md"
run refresh
run verify
check_copies
for root in "${roots[@]}"; do [[ ! -e "$root/retired" ]]; done
grep -qx private "${roots[0]}/local-only/notes"

# A release can change just the executable bit, in either direction.
chmod -x "$repo/skills/sample/scripts/run"
commit nonexecutable
run refresh
run verify
for root in "${roots[@]}"; do [[ ! -x "$root/sample/scripts/run" ]]; done
chmod +x "$repo/skills/sample/scripts/run"
commit executable
run refresh
check_copies

# Skillshare ignores .DS_Store. Do not publish the other changes in this release.
skill sample filtered
touch "$repo/skills/sample/.DS_Store"
commit filtered
reject refresh
run verify
grep -qx second "${roots[0]}/sample/SKILL.md"
mv "$repo/skills/sample/.DS_Store" "$tmp/ignored"
skill sample second
commit restored

mv "$repo" "$tmp/offline"
reject refresh
run verify
mv "$tmp/offline" "$repo"
check_copies

# Bootstrap should never replace an unmanaged copy or follow a linked parent.
mkdir -p "$tmp/conflict/.claude/skills/sample" "$tmp/linked" "$tmp/outside"
echo private >"$tmp/conflict/.claude/skills/sample/SKILL.md"
HOME="$tmp/conflict" reject bootstrap "$url"
grep -qx private "$tmp/conflict/.claude/skills/sample/SKILL.md"
ln -s "$tmp/outside" "$tmp/linked/.agents"
HOME="$tmp/linked" reject bootstrap "$url"
[[ ! -e "$tmp/outside/skills/sample" ]]

ln -s "$tmp/conflict/.claude/skills/sample/SKILL.md" "$repo/skills/sample/escape"
commit "invalid symlink"
reject refresh
run verify
for root in "${roots[@]}"; do [[ ! -e "$root/sample/escape" && ! -L "$root/sample/escape" ]]; done

mv "$repo/skills/sample" "$tmp/sample"
touch "$repo/skills/.gitkeep"
commit empty
reject refresh
run verify
mv "$tmp/sample" "$repo/skills/sample"
check_copies

# Reconfigure a waiting VM to a repository using another Git object format.
export HOME="$tmp/variants"
mkdir "$HOME"
run bootstrap "$url"
reject verify
repo="$tmp/provider-repo"
"${clean_env[@]}" git init -qb main --object-format=sha256 "$repo"
providers=(codex claude antigravity)
for provider in "${providers[@]}"; do
  dir="$repo/skills/edition/$provider"
  mkdir -p "$dir"
  printf '%s\n' '---' 'name: edition' 'description: Provider test' 'version: 1.0.0' \
    '---' "$provider" >"$dir/SKILL.md"
done
commit editions
run bootstrap "file://$repo"
run verify
for i in "${!roots[@]}"; do
  cmp "$repo/skills/edition/${providers[i]}/SKILL.md" \
    "$HOME/${roots[i]#"$tmp/home/"}"/edition/SKILL.md
done
sed -i 's/version: 1.0.0/version: 1.1.0/' "$repo/skills/edition/claude/SKILL.md"
commit mismatch
reject refresh
run verify
echo 'Skill pack integration tests passed.'
