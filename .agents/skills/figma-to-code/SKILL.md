---
name: figma-to-code
description: Implement a screen, component, or design tokens in the React frontend from a Figma link, through the Figma MCP server. Use when someone shares a figma.com link, asks to "implement this design", "build this screen/component from Figma", or to sync tokens/variables from Figma into code.
---

# Figma → code

Follow `docs/design.md` (tokens, naming, principles). Figma links are private: **never** write them into repo files or commit messages.

## Before starting

- Requires the Figma MCP server. If its tools aren't available, stop and ask the person to connect it (e.g. `claude mcp add --transport http figma https://mcp.figma.com/mcp`, then `/mcp` to log in). Don't guess the design from memory or a description.
- You need a link to the specific frame or component (with `node-id`), not just the file.

## Steps

1. **Fetch the design** with the MCP tools: the node's code/structure, its variables, and a screenshot to compare against later.
2. **Map to what exists:**
   - Every color, size, spacing, radius, and font must map to a token in `frontend/src/styles/tokens.css`. If a Figma variable has no token yet, add it there (named after the Figma path, see `docs/design.md`) before using it.
   - Reuse components from `frontend/src/components/` (check the mapping table in `docs/design.md`). Only create a new base component if it is a Figma component too; otherwise compose existing ones inside the feature folder.
3. **Write the code** in the project's own stack and structure, not the MCP's literal output: TypeScript, function components, the agreed styling approach, screens in `src/features/<domain>/`.
   - No hardcoded values, no absolute positioning copied from Figma: use flex/grid.
   - Mobile-first: build the phone layout first, then larger breakpoints if the design has them.
   - Accessible: semantic elements, labels, focus states, AA contrast.
   - No UI text in images; keep strings easy to extract later (i18n is pending).
   - Icons/images: export SVG to `frontend/src/assets/`.
4. **Compare** the result with the Figma screenshot (run the app if possible). List any differences you left on purpose and why.
5. **Update docs:** new tokens or components → `docs/design.md` (mapping table). A styling or design-system decision → ADR via the `adr` skill.

## Report back

What you implemented, which tokens/components you added or reused, any Figma inconsistencies you found (e.g. a raw color not using a variable), and the lint/test results.
