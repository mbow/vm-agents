#!/usr/bin/env bash
# Exercise the pinned Superpowers release without touching real agent settings.
set -Eeuo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
trap 'echo "Superpowers test failed at line $LINENO" >&2; tail -n 8 "$tmp/log" >&2' ERR
touch "$tmp/log"
export HOME="$tmp/home"
clean=(env -i "PATH=$PATH" "HOME=$HOME")
if [[ -n ${SKILLSHARE_ARCHIVE:-} ]]; then
  clean+=("SKILLSHARE_ARCHIVE=$(realpath "$SKILLSHARE_ARCHIVE")")
fi
run() { "${clean[@]}" bash "$project/$1.sh" "${@:2}" > "$tmp/log" 2>&1; }

repo="$tmp/collection"
mkdir -p "$repo"/{skills,third-party} "$HOME"/{.claude,.codex,.gemini/config}
cd "$repo"
cp -a "$project/third-party/superpowers" third-party/
mapfile -t names < <(awk -F/ '/^.*  skills\/[^/]+\/SKILL.md$/ {print $2}' third-party/superpowers/SHA256SUMS)
[[ ${#names[@]} == 15 ]]
for name in "${names[@]}"; do cp -a "$project/skills/$name" skills/; done
sha256sum --check --status third-party/superpowers/SHA256SUMS
"${clean[@]}" git init -qb main
"${clean[@]}" git add skills third-party
"${clean[@]}" git -c user.name=Test -c user.email=test@example.org commit -qm 'Superpowers fixture'

settings="$HOME/.claude/settings.json"
cat > "$settings" <<'JSON'
{"env":{"KEEP":"yes"},"hooks":{
  "SessionStart":[{"hooks":[{"type":"command","command":"impeccable hook"}]}],
  "PostToolUse":[{"hooks":[{"type":"command","command":"existing hook"}]}]}}
JSON
cp "$settings" "$tmp/before"
echo '{"hooks":{}}' > "$HOME/.codex/hooks.json"
echo '{"impeccable":{}}' > "$HOME/.gemini/config/hooks.json"
cd "$tmp"
run bootstrap "file://$repo"
run bootstrap "file://$repo"
run refresh
run refresh
run verify
cmp "$repo/third-party/superpowers/LICENSE" "$HOME/.local/share/skill-pack/licenses/superpowers/LICENSE"

for root in "$HOME"/{.agents,.claude,.gemini/config}/skills; do
  [[ -d "$root" && -z $(find "$root" -type l -print -quit) ]]
  installed=("$root"/*/SKILL.md)
  [[ ${#installed[@]} == 15 ]]
  for name in "${names[@]}"; do
    "${clean[@]}" git -c core.fileMode=true diff --quiet --no-index --no-ext-diff --no-textconv \
      -- "$repo/skills/$name" "$root/$name"
  done
done
jq -e '. == {hooks:{}}' "$HOME/.codex/hooks.json" >/dev/null
jq -e '. == {impeccable:{}}' "$HOME/.gemini/config/hooks.json" >/dev/null
matcher='startup|clear|compact'
jq -e --arg m "$matcher" --slurpfile before "$tmp/before" '
  (.hooks.SessionStart |= map(select(.matcher != $m))) == $before[0]' "$settings" >/dev/null
command=$(jq -er --arg m "$matcher" '
  [.hooks.SessionStart[] | select(.matcher == $m) | .hooks[]]
  | select(length == 1 and .[0].type == "command") | .[0].command' "$settings")
"${clean[@]}" bash -c "$command" <<<'{"hook_event_name":"SessionStart","source":"startup"}' |
  jq -e --rawfile skill "$repo/skills/using-superpowers/SKILL.md" '
    .hookSpecificOutput | .hookEventName == "SessionStart" and
    (.additionalContext | contains($skill | sub("\\n+$"; "")))' >/dev/null

jq --arg m "$matcher" '(.hooks.SessionStart[] | select(.matcher == $m) | .hooks[0].command) = "true"' \
  "$settings" > "$tmp/changed"
mv "$tmp/changed" "$settings"
if run verify; then
  echo 'Verification missed a modified SessionStart command' >&2
  exit 1
fi
# A competing plugin must be reported before any provider is modified.
mkdir -p "$tmp/conflict/.claude"
printf '%s\n' '{"enabledPlugins":{"superpowers@marketplace":true}}' > "$tmp/conflict/.claude/settings.json"
if "${clean[@]}" HOME="$tmp/conflict" bash "$project/bootstrap.sh" "file://$repo" > "$tmp/log" 2>&1; then
  echo 'Unexpected success with existing plugin' >&2
  exit 1
fi
grep -q 'plugin already enabled' "$tmp/log"
for path in .agents .claude .gemini/config; do
  [[ ! -e "$tmp/conflict/$path/skills/using-superpowers" ]]
done
echo 'Superpowers integration tests passed.'
