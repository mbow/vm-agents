# vm-agents
Source of truth for disposable VM's - .md, skills and syncing.

## New Linux VM

Run these commands as the user who runs T3 Code. Git needs noninteractive read access to this repository. The scripts use Bash, Git, jq, curl, tar, diffutils and standard Linux utilities.

```bash
git clone https://github.com/mbow/vm-agents.git
cd vm-agents
./bootstrap.sh --automate
```

Bootstrap checks the Skillshare v0.38.8 archive against a pinned SHA-256 digest, installs private copies of the tools under `~/.local/share/skill-pack/` and runs the first refresh. Linux amd64 and arm64 are supported. A local release tarball can be supplied with `SKILLSHARE_ARCHIVE`.

The optional `--automate` flag adds one block to your Bash login profile and enables a persistent hourly systemd user timer. Omit the flag for manual refreshes. A reconnect to a running T3 server may skip shell login, so the timer also checks for updates.

## Daily use

- Run `./refresh.sh` to fetch the approved release from `main`. A clean installation advances only by fast-forward. Use a Git revert to roll back.
- Run `./verify.sh` to check file contents, executable bits and managed names against the last verified commit without a network connection.
- Both commands are available from anywhere under `~/.local/share/skill-pack/bin/`. Rerun bootstrap after reviewing changes to the scripts themselves.
- Check automated runs with `journalctl --user -u refresh-skills.service -n 20`.

| Agent | Default global directory |
| --- | --- |
| Codex | `~/.agents/skills/` |
| Claude Code | `~/.claude/skills/` |
| Antigravity in T3 | `~/.gemini/config/skills/` |

Publish [shared skills](skills/README.md) once. For [Impeccable](third-party/impeccable/SOURCE.md), each provider gets its own upstream instructions from the same release. The sync installs skill files only. Project hooks, local consent and approvals stay in the projects where you enable them. A local project edition can take precedence over a global copy.

## Safety and recovery

A refresh checks the previous copies, verifies the proposed release in temporary folders and checks live files again after copying. Unmanaged name collisions, edited files, symlinks in the source and releases that would remove every skill are blocked. Keep other Skillshare configurations away from these same targets. Local skills with unrelated names are preserved.

If a fetch fails, the last installation remains available. If a copy fails midway, keep your local edits and inspect the paths reported by verification before retrying. To export the last verified source for comparison, run

```bash
restore=$(mktemp -d)
git --git-dir="$HOME/.local/share/skill-pack/source.git" archive refs/skill-pack/verified skills | tar -x -C "$restore"
printf 'Reference copy in %s\n' "$restore/skills"
```

To stop automatic updates, disable the timer with `systemctl --user disable --now refresh-skills.timer` and remove the marked skill-pack block from the login profile printed by bootstrap. This leaves installed files intact.

Run `bash tests/skill-pack.sh` to test in disposable homes against temporary local Git repositories.
