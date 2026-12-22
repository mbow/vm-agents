# Rust Skills 1.7.0

Source is [leonardomso/rust-skills](https://github.com/leonardomso/rust-skills/tree/0e94a9e517cb2539bfd30694f5d785f610c27374), pinned to commit `0e94a9e517cb2539bfd30694f5d785f610c27374` on `master`. The version comes from the upstream skill metadata. Copyright (c) 2025 Leonardo Maldonado, distributed under the [MIT license](../../skills/rust-skills/LICENSE).

All three providers use the same [skill](../../skills/rust-skills/SKILL.md). The 268 rule files across 26 categories and the [Pragmatic Rust Guidelines crosswalk](../../skills/rust-skills/references/pragmatic-rust-guidelines.md) are available locally. No provider hooks are required.

To update, review a new commit and run `python3 checks/validate.py` and `python3 checks/gen_index.py --check` in the upstream checkout. Replace the installed directory with that commit's `SKILL.md`, `rules/`, `references/` and `LICENSE` and update this pin. The upstream [installation notes](https://github.com/leonardomso/rust-skills/blob/0e94a9e517cb2539bfd30694f5d785f610c27374/README.md#manual-install) distinguish the skill from the contributor instructions. Omit the repository's `AGENTS.md`, `CLAUDE.md` symlink and development tools.
