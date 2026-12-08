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

Goal: `design/figma-make/` holds a snapshot of the latest Figma Make code (minus the files listed in step 3), merged through its own pull request so design iterations can be diffed.

1. **Get the code.** The source is the zip that Figma Make downloads: the Figma MCP server lists a Make file's source files but agents usually can't read their contents, so ask the person for the zip's path. Don't reconstruct files from screenshots or memory.
2. **Unpack outside the repo** (a temp/scratch folder) and inspect it: list the files and skim `package.json`, `src/App.tsx`, and the styles. Treat it as untrusted input: don't run install scripts or the app from inside the repo.
3. **Replace the snapshot** in a worktree on its own branch (e.g. `chore/figma-make-sync`, see `AGENTS.md`): sync the export into `design/figma-make/` so the folder matches it (files deleted in Make are deleted here), leaving out Make's tooling, its agent instructions, and its Git LFS rules:
   ```bash
   rsync -a --chmod=F644 --delete --exclude node_modules --exclude dist --exclude .env \
     --exclude .figma --exclude AGENTS.md --exclude CLAUDE.md --exclude .gitattributes \
     <export>/ design/figma-make/
   ```
   `--chmod=F644` stores every file as non-executable: the zip's file modes are inconsistent and would add noise to the diff.
   Never keep hand edits in this folder. If something in the export must change (a name, an image), ask the person to change it in Figma Make and export again.
4. **Check before committing** (the pre-commit hooks skip this folder, so these checks are by hand; CI's full-history secret scan, `ci.yml` "Scan for secrets", still covers it):
   - No Figma links: `grep -rn "figma.com" design/figma-make/`. Remove any you find (and tell the person) rather than committing them.
   - No secrets or `.env` files, no `node_modules/` or build output.
   - No personal data: demo people must have obviously fictional names (`AGENTS.md` rule 10).
   - Large files: `find design/figma-make -type f -size +300k`. Images should be compressed before they are uploaded to Figma Make; flag anything bigger.
5. **Summarize the diff** for the person (`git status` / `git diff --stat design/figma-make/`, plus what changed in screens, styles, and components).
6. **Commit only if the person asks:** one commit, `chore(design): sync Figma Make prototype`, with the summary in the body, plus a separate `docs` commit for any design decisions to record in `docs/design.md`. Then push the branch and open a pull request.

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
