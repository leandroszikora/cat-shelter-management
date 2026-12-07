# CLAUDE.md

@AGENTS.md

## Claude Code specifics

- `AGENTS.md` (imported above) is the main guide; this file only adds what is specific to Claude.
- **Skills:** the source of truth is `.agents/skills/`. `.claude/skills` is a symlink to that folder, so always create or edit skills in `.agents/skills/<name>/SKILL.md`.
- **Settings:** `.claude/settings.json` (shared, committed) for permissions common to the team; `.claude/settings.local.json` is personal and gitignored.
- **Memory:** anything useful to the team goes in `AGENTS.md`, not in Claude's personal memory.
