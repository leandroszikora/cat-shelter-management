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

## Design decisions

Product and UX decisions taken while iterating on the design (mostly in Figma Make). The design is still being explored, so every entry has a status:

| Status | Meaning |
|---|---|
| **Exploring** | Being tried out; may change. Don't build on it yet. |
| **Decided** | Chosen. This is what gets implemented in `frontend/`. |
| **Discarded** | Tried and dropped, with the reason, so it isn't tried again. |
| **Deferred** | Agreed to leave for later; not part of the current iteration. |

When a decision changes, update its status and add the new one with its date instead of deleting the old one.

### Iteration 1 scope (2026-12-07)

The first iteration is designed for a **single generic user view**: no logged-in state and no differences by role. It covers three tabs:

1. **Shifts** (*Torns*): the weekly overview of shifts.
2. **Team and duties** (*Equip i funcions*): the volunteers and each person's main duty.
3. **My shifts** (*Els meus torns*): the shifts of the selected profile.

Designing the logged-in app, the role-based views (`volunteer` / `coordinator`), and defining what each role can see and do are follow-up tasks.

### Decisions (2026-12-07)

**Visual style** · Decided
- Palette taken from degats.org: cream background, peach and orange accents, brown text, white cards.
- Shift status: **green** = covered, **red** = not covered, always together with a text label (never color alone).
- Extras are highlighted in soft yellow; socialization in lilac, showing the cat's name.
- A key icon 🔑 marks people who are delegates.
- The header includes a photo of a cat.

**Typography** · Decided
- Font: **Manrope**. Bold headings, prominent figures in the weekly summary, quieter text for dates and details.

**Navigation and languages** · Decided
- Three tabs: Shifts, Team and duties, My shifts.
- Catalan is the default UI language; the language selector order is **Català → Castellano → English**.
- Dropdowns keep the arrow away from the edge.

**Shifts** · Decided
- Default view: one week, Monday to Sunday, in a single row with **one column per day**. The responsive (wrapping) layout is kept as an alternative view.
- Each day has a **morning shift (10:00–12:30)** and an **afternoon shift (18:00–20:30)**; the times are editable.
- A shift is **covered** when it has **at least two people, one of them a delegate**.
- Weekly summary: coverage as a ratio (e.g. **9/14** covered), the dates of the selected week, the number of people assigned, and the uncovered shifts.
- Extras and socialization are shown inside the shift they belong to.

**Team and duties** · Decided
- List of volunteers **sorted alphabetically by name**, with each person's main duty and a key next to delegates.

**My shifts** · Decided
- Shows **only this week's shifts assigned to the selected profile**, with times, coverage status, and extras and socialization when they apply.
- Includes a list of the main morning and afternoon duties (placeholder content for now).
- Has a slot for the **responsibilities guide (PDF)**; the document hasn't been received yet.

**Discarded**
- Night shift.
- Standalone tasks, and a checklist of basic tasks inside the calendar.
- The "Scheduled shifts" counter: the total (14) alone doesn't say how many shifts still need people. Replaced by the covered ratio.

**Deferred**
- Backend, real login, and shared saving. The prototype uses demo profiles and changes are reset on reload.

### Open questions raised by these decisions

These decisions touch things outside the design and need to be agreed with the team (and recorded in `AGENTS.md`, the data model, or an ADR) before implementation:

- **Languages:** `AGENTS.md` says the UI languages are still to be decided and not to hardcode a choice. Catalan by default with Spanish and English needs to go through the i18n task (Phase 1 in the roadmap) or be brought forward.
- **Delegates:** "delegate" is a new concept. Is it a third role, or a flag on volunteers? It affects the users model, the permissions table, and the coverage rule.
- **Coverage vs. capacity:** the shifts model planned for v0.3 has a numeric capacity. "At least two people, one a delegate" is a different rule and has to be modeled.
- **Fixed morning/afternoon slots:** answers the open question in the v0.3 shifts model task (fixed slots vs. free times). It needs to be confirmed there.
- **Extras, socialization, and main duty:** new concepts (socialization is linked to a cat, and cat records are Phase 2). They need a definition and a place in the data model, or to be left out of v0.
- **Mobile-first:** seven day columns don't fit at 360px; the phone layout (e.g. a list by day) still needs to be designed.
- **Contrast:** peach/orange on cream has to be checked for WCAG AA before turning the palette into tokens.

## Workflow

1. The design is done in Figma: in a Figma Design file using variables, components, and auto layout, or iterated in Figma Make.
2. Figma Make iterations are synced into `design/figma-make/` with the [`figma-to-code`](../.agents/skills/figma-to-code/SKILL.md) skill.
3. A screen or component is implemented in `frontend/` from its Figma link or from the synced prototype, with the same skill.
4. New tokens or components go through `tokens.css` and this document first, then into screens.
