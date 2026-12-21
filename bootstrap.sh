#!/usr/bin/env bash
# Usage: ./bootstrap.sh [--automate] [Git URL or local Git repository]
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=verify.sh
source "$here/verify.sh"
automate=false
if [[ ${1:-} == --automate ]]; then automate=true; shift; fi
if (( $# > 1 )) || [[ ${1:-} == -* ]]; then
  printf 'Usage: %s [--automate] [REPO]\n' "$0" >&2
  exit 2
fi
for cmd in git jq curl tar sha256sum flock timeout realpath diff; do
  command -v "$cmd" >/dev/null || die "Missing dependency: $cmd"
done
url=${1:-${SKILLS_REPO:-}}
[[ $(realpath -m -- "$state") == "$state" && ! -L "$state/bin" && ! -L "$repo" ]] ||
  die "Refusing symlinked state in $state"
mkdir -p "$state/bin"
exec 9<"$state"
flock -w 90 9 || die 'Another skill-pack operation is still running.'
current=$(source_git remote get-url origin 2>/dev/null || true)
url=${url:-${current:-https://github.com/mbow/vm-agents.git}}
[[ -n "$url" && "$url" != -* ]] || die 'Pass the skills repository URL or set SKILLS_REPO.'
if [[ -d "$url" ]]; then url=$(realpath -- "$url"); fi
resolved=$(git ls-remote --get-url "$url")
if [[ -n "$current" && "$current" != "$resolved" ]] && source_git show-ref --verify -q "$receipt"; then
  die 'Already managing skills from another repository.'
fi

# Pin both the tool and archive digest. Never run an installer from the network.
version=0.38.8
case $(uname -sm) in
  'Linux x86_64') arch=amd64; digest=86b533af64297b93952015b70586693b100df0ca0e5237201d0c4bcb89eb5aa0 ;;
  'Linux aarch64') arch=arm64; digest=fbacf319dfe17aacf0f00ffeedc0b545de8529332422eb40f221e2c60992da53 ;;
  *) die 'This installer supports Linux x86_64 and arm64.' ;;
esac
tmp=$(mktemp -d "$state/bootstrap.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
archive=${SKILLSHARE_ARCHIVE:-}
if [[ -z "$archive" ]]; then
  archive="$tmp/skillshare.tar.gz"
  curl -fsSL --retry 2 --max-time 60 -o "$archive" \
    "https://github.com/runkids/skillshare/releases/download/v$version/skillshare_${version}_linux_$arch.tar.gz"
fi
printf '%s  %s\n' "$digest" "$archive" | sha256sum --check --status ||
  die 'Skillshare archive checksum mismatch.'
tar -xzf "$archive" -C "$tmp" skillshare
install -m 0755 "$tmp/skillshare" "$here/refresh.sh" "$here/verify.sh" "$here/superpowers.sh" "$state/bin/"
if [[ "$current" != "$resolved" ]]; then
  # Clone negotiates the remote object format. Git init would assume SHA-1.
  GIT_TERMINAL_PROMPT=0 timeout 60s git clone -q --bare --no-local --single-branch \
    --no-tags --branch main -- "$url" "$tmp/source.git"
  if [[ -e "$repo" ]]; then
    [[ -n "$current" ]] || die "Unexpected existing Git directory: $repo"
    mv -- "$repo" "$state/previous-${tmp##*/}.git"
  fi
  mv -- "$tmp/source.git" "$repo"
fi
exec 9<&-
VM_AGENTS_BOOTSTRAP=1 "$state/bin/refresh.sh"
if ! "$automate"; then exit 0; fi

# An interactive login requests a refresh. The timer also covers long-lived T3 sessions.
units="$HOME/.config/systemd/user"
profile="$HOME/.profile"
for candidate in "$HOME/.bash_profile" "$HOME/.bash_login"; do
  if [[ -f "$candidate" ]]; then profile=$candidate; break; fi
done
systemctl --user show-environment >/dev/null || die 'A user systemd manager is required for --automate.'
mkdir -p "$units"
marker='# Managed by skill-pack bootstrap.sh'
for file in "$units"/refresh-skills.{service,timer}; do
  if [[ -L "$file" ]] || { [[ -e "$file" ]] && ! grep -Fxq "$marker" "$file"; }; then
    die "Unmanaged unit: $file"
  fi
done
[[ ! -L "$profile" ]] || die "Refusing to edit symlinked profile $profile"
cat > "$units/refresh-skills.service" <<UNIT
$marker
[Unit]
Description=Sync and verify the approved agent skills
[Service]
Type=oneshot
ExecStart=%h/.local/share/skill-pack/bin/refresh.sh
UNIT
cat > "$units/refresh-skills.timer" <<UNIT
$marker
[Unit]
Description=Check agent skill updates hourly
[Timer]
OnCalendar=hourly
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --now refresh-skills.timer
if ! grep -Fxq "$marker" "$profile" 2>/dev/null; then
  printf '\n%s\n' "$marker" >> "$profile"
  cat >> "$profile" <<'LOGIN'
case $- in
  *i*) systemctl --user start refresh-skills.service ||
    printf '%s\n' 'Skill refresh failed. See journalctl --user -u refresh-skills.service' >&2 ;;
esac
# End skill-pack
LOGIN
fi
printf 'Enabled hourly refresh and interactive login checks in %s\n' "$profile"
