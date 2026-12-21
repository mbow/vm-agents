# Shared skills

Publish skills in [mbow/vm-agents](https://github.com/mbow/vm-agents). Each directory under `skills/` is one skill installed on every configured VM. Add the complete skill, including any scripts, references and assets. For example, a skill named `review-go` lives in `skills/review-go/SKILL.md` and can reference `scripts/check.sh` within that directory.

For skills that ship different instructions for each provider, use `skills/<name>/{codex,claude,antigravity}/SKILL.md`. Include all three editions of the same version with their original support files. Each frontmatter must declare an unquoted `name` and `version` on separate lines. A nested `metadata.version` also works. If a shared `SKILL.md` exists directly under `skills/<name>/`, all agents receive that entire directory.

Use lowercase letters, digits and single hyphens in the name. Match the directory to the skill's frontmatter `name`. Include a useful `description`. Commit executable scripts with their executable bit set. Avoid symlinks, nested skill collections, platform-specific plugin dependencies and generated files.

Review the files before merging to `main`. Every configured VM will pick up the release on refresh. Removing a directory removes its verified managed copies. An empty release is blocked once a VM has installed a nonempty collection.
