# Godot 4.8 skill selection

Eight skills are vendored from [gamedev-skills/awesome-gamedev-agent-skills v3.1.0](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/2edd54a2af7234030770e862b155057df79988be/skills/godot), commit `2edd54a2af7234030770e862b155057df79988be`. Each skill includes the original Apache 2.0 license and attribution as `LICENSE.md` and `NOTICE.md`.

| Skill | Included files beyond Markdown |
| --- | --- |
| [3D essentials](../../skills/godot-3d-essentials/SKILL.md) | `assets/check_3d_scene.gd` |
| [Nodes and scenes](../../skills/godot-nodes-scenes/SKILL.md) | `scripts/check_godot_project.py` |
| [Headless testing](../../skills/godot-gdscript-headless-testing/SKILL.md) | None |
| [Physics](../../skills/godot-physics/SKILL.md) | None |
| [Resources](../../skills/godot-resources/SKILL.md) | None |
| [Shaders](../../skills/godot-shaders/SKILL.md) | None |
| [Signals and groups](../../skills/godot-signals-groups/SKILL.md) | None |
| [UI controls](../../skills/godot-ui-control/SKILL.md) | None |

## Local changes

The seven skill guides that mentioned a bundled validator mark it as optional and require an explicit request. The 3D guide also makes frame capture opt-in. The headless testing guide, all reference files and both validators are unchanged. Neither validator is an install, refresh or session hook. Markdown examples are instructions and are not automatically executed.

## Run a manual check

Use only trusted projects. Replace the project and scene paths below. This example uses the Codex copies. Claude Code and Antigravity receive the same files.

```bash
export PROJECT=/absolute/path/to/godot_client
skills="$HOME/.agents/skills"
python3 -I -B "$skills/godot-nodes-scenes/scripts/check_godot_project.py" "$PROJECT" --json
GODOT_MCP_HEADLESS_CHILD=1 godot --headless --path "$PROJECT" \
  --script "$skills/godot-3d-essentials/assets/check_3d_scene.gd" -- res://level.tscn
```

The static checker needs Python 3.10+ and can follow symlinks while reading project files. The scene checker uses Godot 4.8, loads a scene and instantiates its nodes. That can run autoloads, scripts and native extensions even in headless mode. A passing result checks scene structure and visibility conditions. It cannot confirm rendered appearance.

Before updating, inspect the tagged source, review the script changes and reapply the manual validation instructions. Keep both scripts as regular files without executable bits. From the collection root, run `sha256sum --check third-party/godot/SHA256SUMS` to verify the reviewed copies. Retest with a working scene, a missing resource and a missing camera.
