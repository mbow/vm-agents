#!/bin/bash
# Linux integration for the pinned Claude Code SessionStart hook.
set -euo pipefail

# Claude runs the locally bootstrapped adapter, never an arbitrary command
# supplied by the collection. The upstream hook locates ../skills via $0.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  export CLAUDE_PLUGIN_ROOT="$HOME/.claude"
  export PATH="/usr/bin:/bin:${PATH:-}"
  [[ -f "$CLAUDE_PLUGIN_ROOT/skills/using-superpowers/SKILL.md" ]] || exit 0
  unset CURSOR_PLUGIN_ROOT COPILOT_CLI MUSE_PLUGIN_ROOT
  "$CLAUDE_PLUGIN_ROOT/hooks/vm-agents-superpowers" |
    jq -ce '.hookSpecificOutput.additionalContext +=
      "\nThese are standalone skills. For superpowers:<name>, invoke the bare skill name <name> with the Skill tool."'
  exit 0
fi

# Sourced by verify.sh. Only the reviewed 7.1.0 bundle can opt into this
# integration. Changing the pin requires reviewing and rerunning bootstrap.
extract_superpowers() {
  local commit=$1 out=$2 prefix=third-party/superpowers
  source_git cat-file -e "$commit:$prefix" 2>/dev/null || return 0
  source_git archive "$commit" "$prefix" | tar -xm -C "$out"
  [[ -z $(find "$out/$prefix" -type l -print -quit) ]] || die 'Symlink in Superpowers metadata.'
  (
    cd "$out"
    printf '%s  %s\n' 84decf416993b6cb1761443fbbdff38e8db6affd9c27a7ce6511169d39f0178a \
      "$prefix/SHA256SUMS" | sha256sum --check --status ||
      die 'Unexpected Superpowers pin. Review the release and rerun bootstrap.'
    sha256sum --check --strict --quiet "$prefix/SHA256SUMS" ||
      die 'Superpowers 7.1.0 does not match the pinned release.'
  )
}

# Check for conflicts before any live copy, then merge just our own entry.
superpowers_hook() {
  local action=$2 bundle="$1/third-party/superpowers"
  [[ -d "$bundle" ]] || return 0
  local base="$HOME/.claude" settings="$HOME/.claude/settings.json"
  local hook="$base/hooks/vm-agents-superpowers" entry config tmp file
  local license="$HOME/.local/share/skill-pack/licenses/superpowers/LICENSE"
  local adapter="$HOME/.local/share/skill-pack/bin/superpowers.sh"
  [[ -x "$adapter" && ! -L "$adapter" ]] || die 'Run bootstrap.sh to install the local Claude adapter.'
  for file in "$settings" "$hook" "$license"; do
    [[ ! -L "$file" && $(realpath -m -- "$file") == "$file" ]] ||
      die "Refusing linked Superpowers target: $file"
    [[ ! -e "$file" || -f "$file" ]] || die "Unexpected file type: $file"
  done
  if [[ -f "$hook" ]]; then
    if [[ ! -x "$hook" ]] || ! cmp -s "$bundle/hooks/session-start" "$hook"; then
      die "Modified Superpowers hook: $hook"
    fi
  fi
  if [[ -f "$license" ]]; then
    cmp -s "$bundle/LICENSE" "$license" || die "Modified license: $license"
  fi
  config=$settings
  if [[ ! -f "$settings" ]]; then
    config="$1/empty-claude-settings.json"
    printf '{}\n' > "$config"
  fi
  # Keep the upstream matcher, shell and synchronous behavior. The plugin
  # runner is replaced with a stable path that works without a plugin install.
  entry=$(jq -c '.hooks.SessionStart[0] |
    .hooks[0].command = "\"$HOME/.local/share/skill-pack/bin/superpowers.sh\"" |
    del(.hooks[0].powershell)' "$bundle/hooks/hooks.json")
  local status
  status=$(jq -er --argjson entry "$entry" '
    if type != "object" or .disableAllHooks == true or
      (.hooks != null and (.hooks | type) != "object") or
      (.hooks.SessionStart != null and (.hooks.SessionStart | type) != "array")
      then error("Claude hooks unavailable") else . end |
    if (.enabledPlugins // {} | to_entries | any(.value and (.key | startswith("superpowers@"))))
      then error("Superpowers Claude plugin already enabled") else . end |
    [.hooks.SessionStart[]? | select(any(.hooks[]?; (.command // "") | contains("superpowers")))] |
    if . == [$entry] then "ok" elif length == 0 then "missing"
    else error("Conflicting Superpowers SessionStart hook") end
  ' "$config") || die "Review Claude settings at $settings"
  if [[ "$action" == check ]]; then
    [[ "$status" == ok && -x "$hook" && -f "$license" ]] ||
      die 'Superpowers integration incomplete. Rerun bootstrap.sh.'
  elif [[ "$action" == install ]]; then
    [[ -f "$license" ]] || install -D -m 0644 "$bundle/LICENSE" "$license"
    [[ -f "$hook" ]] || install -D -m 0755 "$bundle/hooks/session-start" "$hook"
    if [[ "$status" == missing ]]; then
      tmp=$(mktemp "$base/.vm-agents-settings.XXXXXXXX")
      if ! jq --argjson entry "$entry" '.hooks.SessionStart += [$entry]' "$config" > "$tmp" ||
         ! mv -T -- "$tmp" "$settings"; then
        rm -f -- "$tmp"
        die 'Could not install the Superpowers hook.'
      fi
    fi
  fi
}
