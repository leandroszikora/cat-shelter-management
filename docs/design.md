# Design system

How the app's own visual design gets from Figma into code.

## Source of truth

- **Design:** private Figma files owned by the team. Figma links are **never** committed to the repo (code, docs, or commit messages); ask the team for the link when you need it. Two kinds of file are in use:
  - a **Figma Design** file (frames, components, variables), and
  - a **Figma Make** prototype: an interactive React app generated in Figma, used to iterate on screens and flows. Its code is kept in the repo as a snapshot (see [Figma Make prototype](#figma-make-prototype)).
- **Code:** design tokens and base components in `frontend/`. Once something is in code, the code is what ships; if it drifts from Figma, fix whichever one is wrong and tell the team.

## Principles

- **Mobile-first.** Volunteers mostly use the app on their phones; every screen must work at 360px width before it's laid out for desktop.
- **Accessible.** WCAG 2.1 AA contrast, visible focus states, every form field has a label, nothing relies on color alone (e.g. a full shift shows a text/icon, not just a red tint).
- **Calm and clear.** Shift status (open, full, signed up) must be readable at a glance.
- **Multilingual.** The UI is in Catalan (default), Spanish, and English ([ADR 0008](adr/0008-internationalize-the-frontend-with-react-i18next.md)): don't bake text into images and leave room for longer strings, since the same text can be much longer in another language.

## Tokens

Tokens are CSS custom properties defined in `frontend/src/styles/tokens.css`, generated from the Figma variables or, for screens designed in Figma Make, extracted from the prototype's styles (`design/figma-make/src/index.css` and the values its components use). Components use tokens only: no hex colors, raw pixel sizes, or font names inside components.

Naming mirrors the Figma variable path, lowercase with dashes (`color/primary/500` → `--color-primary-500`):

| Group | Prefix | Examples |
|---|---|---|
| Color | `--color-` | `--color-primary-500`, `--color-surface`, `--color-text-muted`, `--color-danger` |
| Typography | `--font-`, `--text-`, `--leading-` | `--font-body`, `--text-sm`, `--leading-tight` |
| Spacing | `--space-` | `--space-1` … `--space-8` |
| Radius | `--radius-` | `--radius-sm`, `--radius-full` |
| Shadow | `--shadow-` | `--shadow-card` |
| Breakpoints | (in code, see below) | `sm`, `md`, `lg` |

Semantic tokens (`--color-surface`, `--color-danger`) reference palette tokens (`--color-neutral-50`, `--color-red-600`); components should prefer semantic tokens. Dark mode, if added, only redefines semantic tokens.

> The concrete values and the styling approach (Tailwind theme fed by these tokens vs. CSS Modules) are pending: they will be recorded in an ADR as part of the design-system task.

## Components

Base components live in `frontend/src/components/`, one folder each. Their names and variants match the Figma components (`Button / primary / sm` → `<Button variant="primary" size="sm">`).

| Figma component | Code component | Status |
|---|---|---|
| — | — | (none yet) |

Keep this table up to date when a component is added or renamed.

## Assets

Icons and the logo are exported from Figma as SVG into `frontend/src/assets/` (icons in `assets/icons/`, kebab-case file names). Photos and illustrations are optimized before committing.

## Figma Make prototype

The Figma Make prototype's code is versioned in `design/figma-make/` so every design iteration is saved and can be diffed.

- **It is a reference, not the app.** Nothing in `frontend/` imports from `design/figma-make/`, it is not built, linted, or tested in CI, and its dependencies are not ours (they don't count as new project dependencies). Its mock data and texts are placeholders.
- **It is a snapshot, never edited by hand.** Each sync replaces the whole folder with the latest export from Figma Make, so local edits would be lost. Change the design in Figma Make and sync again.
- **Syncing** is done with the [`figma-to-code`](../.agents/skills/figma-to-code/SKILL.md) skill (Figma Make section): export the code from Figma Make, replace the folder, check it has no Figma links or secrets, and commit it on its own as `chore(design): sync Figma Make prototype`, with a short summary of what changed in the body.
- **Porting** to `frontend/` happens as a separate step: tokens and base components first, then screens, adapted to our stack and the principles above.

## Workflow

1. The design is done in Figma: in a Figma Design file using variables, components, and auto layout, or iterated in Figma Make.
2. Figma Make iterations are synced into `design/figma-make/` with the [`figma-to-code`](../.agents/skills/figma-to-code/SKILL.md) skill.
3. A screen or component is implemented in `frontend/` from its Figma link or from the synced prototype, with the same skill.
4. New tokens or components go through `tokens.css` and this document first, then into screens.
