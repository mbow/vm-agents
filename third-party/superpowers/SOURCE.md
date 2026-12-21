# Superpowers 7.1.0

- Upstream [obra/superpowers](https://github.com/obra/superpowers/releases/tag/v7.1.0), tag `v7.1.0`, commit [522986dabe61efd8bee711a6ffe30df679cf6195](https://github.com/obra/superpowers/commit/522986dabe61efd8bee711a6ffe30df679cf6195).
- Original Git skills tree `fe8a9b74848733c3b7f4c88d2eaf74f2134f396d`. All 15 directories with 81 files, including 10 executable helpers, are copied as siblings in [skills/](../../skills/). The execution helpers call scripts in the subagent skill by relative path.
- Copyright (c) 2025 Jesse Vincent. Distributed under the [MIT license](LICENSE). The original [code of conduct](CODE_OF_CONDUCT.md), [hook declaration](hooks/hooks.json), [session hook](hooks/session-start) and [cross-platform launcher](hooks/run-hook.cmd) are included unchanged.

From the collection root, run `sha256sum --strict --check --quiet third-party/superpowers/SHA256SUMS` to check all vendored bytes. The [adapter](../../superpowers.sh) pins the checksum file itself. The Claude hook is installed as `~/.claude/hooks/vm-agents-superpowers` so the upstream script can read its sibling `../skills/using-superpowers/SKILL.md`. The MIT license is also installed in `~/.local/share/skill-pack/licenses/superpowers/LICENSE`.

For an intentional upgrade, inspect a new tag, review hook changes and copy the complete Git trees while preserving executable bits. Regenerate [SHA256SUMS](SHA256SUMS) in Git path order for the skill files, then the five support files in their existing order. Update the adapter pin and this provenance record together. Run both integration tests and rerun bootstrap on each VM. Refresh never executes a new hook from an unreviewed release.
