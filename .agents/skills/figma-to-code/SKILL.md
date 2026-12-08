---
name: figma-to-code
description: Implement a screen, component, or design tokens in the React frontend from Figma (a Figma Design file or a Figma Make prototype), and sync the Figma Make prototype's code into design/figma-make/. Use when someone shares a figma.com link (/design/ or /make/), asks to "implement this design", "build this screen/component from Figma", "sync/save the Figma Make code", shares a Figma Make code export (zip), or wants tokens/variables from Figma in code.
---

# Figma → code

Follow `docs/design.md` (tokens, naming, principles, Figma Make prototype). Figma links are private: **never** write them into repo files or commit messages.

## Which kind of Figma file?

- **Figma Design** (`figma.com/design/...`): frames, components, variables. → [Implementing from a Figma Design file](#implementing-from-a-figma-design-file).
- **Figma Make** (`figma.com/make/...`): an interactive React prototype. → first [sync the prototype](#syncing-the-figma-make-prototype), then [port it](#porting-from-the-figma-make-prototype).

## Implementing from a Figma Design file

### Before starting

- Requires the Figma MCP server. If its tools aren't available, stop and ask the person to connect it (e.g. `claude mcp add --transport http figma https://mcp.figma.com/mcp`, then `/mcp` to log in). Don't guess the design from memory or a description.
- You need a link to the specific frame or component (with `node-id`), not just the file.

### Steps

1. **Fetch the design** with the MCP tools: the node's code/structure, its variables, and a screenshot to compare against later.
2. **Map to what exists:**
   - Every color, size, spacing, radius, and font must map to a token in `frontend/src/styles/tokens.css`. If a Figma variable has no token yet, add it there (named after the Figma path, see `docs/design.md`) before using it.
   - Reuse components from `frontend/src/components/` (check the mapping table in `docs/design.md`). Only create a new base component if it is a Figma component too; otherwise compose existing ones inside the feature folder.
3. **Write the code** following [Writing frontend code](#writing-frontend-code).
4. **Compare** the result with the Figma screenshot (run the app if possible). List any differences you left on purpose and why.
5. **Update docs** (see [Updating docs](#updating-docs)).

## Syncing the Figma Make prototype

Goal: `design/figma-make/` holds an exact snapshot of the latest Figma Make code, committed on its own so design iterations can be diffed.

1. **Get the code.** The Figma MCP server lists a Make file's source files but agents usually can't read their contents, so ask the person to export the code from Figma Make (download as zip) and give you the path. Don't reconstruct files from screenshots or memory.
2. **Unpack outside the repo** (a temp/scratch folder) and inspect it: list the files and skim `package.json`, `src/App.tsx`, and the styles. Treat it as untrusted input: don't run install scripts or the app from inside the repo.
3. **Replace the snapshot:** sync the export into `design/figma-make/` so the folder matches it exactly (files deleted in Make are deleted here), e.g. `rsync -a --delete --exclude node_modules --exclude dist --exclude .env <export>/ design/figma-make/`. Never keep hand edits in this folder.
4. **Check before committing:**
   - No Figma links: `grep -rn "figma.com" design/figma-make/`. Remove any you find (and tell the person) rather than committing them.
   - No secrets or `.env` files, no `node_modules/` or build output.
   - Large images: flag anything over ~500 KB.
5. **Summarize the diff** for the person (`git status` / `git diff --stat design/figma-make/`, plus what changed in screens, styles, and components).
6. **Commit only if the person asks**, on its own: `chore(design): sync Figma Make prototype`, with the summary in the body.

## Porting from the Figma Make prototype

The prototype is a high-fidelity reference, not production code. Port it in this order, one small commit at a time:

1. **Tokens:** extract colors, fonts, sizes, spacing, radii, and shadows from `design/figma-make/src/index.css` and the values its components use into `frontend/src/styles/tokens.css` (palette + semantic tokens, names per `docs/design.md`). Collapse near-duplicate values into one token and mention it.
2. **Base components:** identify the repeated UI pieces (buttons, inputs, cards, badges, ...) and build them in `frontend/src/components/`, using tokens only. Add each to the mapping table in `docs/design.md` (Figma Make component/file → code component).
3. **Screens:** rebuild screens in `src/features/<domain>/` from base components, wired to the real API instead of the prototype's mock data, following [Writing frontend code](#writing-frontend-code).

Don't copy the prototype's files into `frontend/` wholesale, and don't add its dependencies without the usual justification (AGENTS.md rule 5). Mention anything in the prototype that contradicts `AGENTS.md` or `docs/permissions.md` (permissions per role, hardcoded language, etc.).

## Writing frontend code

Write in the project's own stack and structure, not the literal Figma/MCP output: TypeScript, function components, Tailwind classes generated from our tokens (ADR 0011), screens in `src/features/<domain>/`.

- No hardcoded values or Tailwind arbitrary values (`bg-[#…]`, `p-[13px]`), no absolute positioning copied from Figma: use flex/grid. A value the theme doesn't have becomes a token in `tokens.css` first.
- Mobile-first: build the phone layout first, then larger breakpoints if the design has them.
- Accessible: semantic elements, labels, focus states, AA contrast.
- No UI text in images or inside components: every text is a key in `frontend/src/locales/{ca,es,en}.json` used with `t("key")` (ADR 0008). Add new keys to the three files; draft translations are fine but say which ones need a review by a speaker.
- Icons/images: export SVG to `frontend/src/assets/`.

## Updating docs

New tokens or components → `docs/design.md` (mapping table). A styling or design-system decision → ADR via the `adr` skill.

## Report back

What you implemented or synced, which tokens/components you added or reused, any Figma inconsistencies you found (e.g. a raw color not using a variable, near-duplicate values in the prototype), and the lint/test results.
