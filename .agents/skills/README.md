# Shared skills

Reusable skills for every agent on the project (Claude Code, Antigravity, ...).

Each skill is a folder with a `SKILL.md`:

```
.agents/skills/<skill-name>/
├── SKILL.md        # frontmatter (name, description) + instructions
└── ...             # optional supporting scripts or files
```

```markdown
---
name: skill-name
description: What it does and when to use it (this is what the agent reads to decide whether to load it).
---

Instructions...
```

`.claude/skills` is a symlink to this folder, so Claude Code finds them without duplicating anything.
