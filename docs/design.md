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

Tokens are CSS custom properties defined in the Tailwind `@theme` block of `frontend/src/styles/tokens.css` ([ADR 0011](adr/0011-style-the-frontend-with-tailwind-and-design-tokens.md)), generated from the Figma variables or, for screens designed in Figma Make, extracted from the prototype's styles (`design/figma-make/src/index.css` and the values its components use). Components use tokens only, through Tailwind classes generated from them: no hex colors, raw pixel sizes, font names, or arbitrary values (`bg-[#…]`) inside components.

Naming mirrors the Figma variable path, lowercase with dashes (`color/primary/500` → `--color-primary-500`), under Tailwind's namespaces so each token becomes a class (`--color-surface` → `bg-surface`):

| Group | Prefix | Examples |
|---|---|---|
| Color | `--color-` | `--color-primary-500`, `--color-surface`, `--color-muted`, `--color-danger` |
| Typography | `--font-`, `--text-`, `--leading-` | `--font-body`, `--text-sm`, `--leading-tight` |
| Spacing | `--spacing-` | `--spacing-1` … `--spacing-8` |
| Radius | `--radius-` | `--radius-sm`, `--radius-full` |
| Shadow | `--shadow-` | `--shadow-card` |
| Breakpoints | `--breakpoint-` | `--breakpoint-sm`, `--breakpoint-md`, `--breakpoint-lg` |

Semantic tokens (`--color-surface`, `--color-danger`) reference palette tokens (`--color-neutral-50`, `--color-red-600`); components should prefer semantic tokens. Dark mode, if added, only redefines semantic tokens.

A color name never contains a `text-`, `bg-`, or `border-` segment, because Tailwind already prefixes it with one: `--color-text-muted` would give the class `text-text-muted`, so name it `--color-muted`.

Tailwind's default colors and fonts are reset, so only our tokens exist (`white` and `black` included: define them as `--color-white` and `--color-black` when needed); spacing, type sizes, radii, and shadows use Tailwind's default scale until the design defines its own. The concrete values are still pending.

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
- **Syncing** is done with the [`figma-to-code`](../.agents/skills/figma-to-code/SKILL.md) skill (Figma Make section): download the code from Figma Make as a zip, replace the folder with it, check it has no Figma links, secrets, or personal data, and open a pull request with a single commit, `chore(design): sync Figma Make prototype`, with a short summary of what changed in the body.
- **Left out of the snapshot:** `.figma/` (Figma Make's own tooling), `AGENTS.md` and `CLAUDE.md` (instructions for Figma Make's agent, which our agents would otherwise load in this folder), and `.gitattributes` (Git LFS rules; the repo doesn't use LFS). Without `.figma/` the snapshot doesn't build on its own (`vite.config.ts` reads `.figma/make/site.json`), which is fine for a reference.
- **Images** are compressed before they are uploaded to Figma Make (under ~300 KB each), because the export ships them as they are. The pre-commit hooks skip this folder, so the size check is done by hand; CI's full-history secret scan still covers it.
- **Demo data** uses obviously fictional names (*Alex Demo*, *Berta Demo*, ...), never real people.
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

### Decisions (2026-12-07, statuses reviewed 2026-12-08)

Entries that depend on an open question below stay **Exploring** until it's closed, even if they're settled in the prototype.

**Visual style** · Decided
- Shift status: **green** = covered, **red** = not covered, always together with a text label (never color alone).
- A key icon 🔑 marks people who are delegates.
- The header includes a photo of a cat.

**Palette** · Decided (2026-12-08; was Exploring until the contrast check)
- Palette taken from degats.org: cream background, peach and orange accents, brown text, white cards.
- Contrast checked on 2026-12-08: every text color passes WCAG AA on its background (accent on cream 5.8:1, white on the orange button 5.1:1, muted text 6–6.5:1, status and highlight labels 7–8:1). Card borders are 2.3:1, which is fine because a status is always also given as text.

**Typography** · Decided
- Font: **Manrope**. Bold headings, prominent figures in the weekly summary, quieter text for dates and details.

**Navigation** · Decided
- Three tabs: Shifts, Team and duties, My shifts.
- Dropdowns keep the arrow away from the edge.

**Languages** · Decided (2026-12-08)
- Catalan is the default UI language; the language selector order is **Català → Castellano → English**.
- How texts, language detection, and translation reviews work: [ADR 0008](adr/0008-internationalize-the-frontend-with-react-i18next.md).

**Shifts: weekly summary** · Decided
- Coverage as a ratio (e.g. **9/14** covered), the dates of the selected week, the number of people assigned, and the uncovered shifts.

**Shifts: layout** · Exploring
- 2026-12-07: default view: one week, Monday to Sunday, in a single row with **one column per day**. The responsive (wrapping) layout is kept as an alternative view.
- 2026-12-08: the order is swapped. The **adaptive view** (one day per row on phones, more per row on wider screens) is the default and first option; the week in columns is the second, selectable option.
- Pending the phone layout, starting with the top of the page (navigation and header), which is being rethought.

**Shifts: slots and coverage** · Decided (2026-12-08)
- Each day has a **morning shift (10:00–12:30)** and an **afternoon shift (18:00–20:30)**, generated from editable slot templates; each shift keeps its own times, so one can be moved or an extra one added.
- A shift is **covered** when it has at least its minimum number of people (**two** by default) and **at least one delegate**. A shift also has a maximum capacity that blocks sign-ups when full.

**Extras and socialization** · Exploring
- Shown inside the shift they belong to: extras highlighted in soft yellow, socialization in lilac showing the cat's name.
- Extras are free text in the shift's notes (agreed 2026-12-08); how socialization is entered is still open (see open questions).

**Team and duties** · Decided
- List of volunteers **sorted alphabetically by name**, with each person's main duty and a key next to delegates.
- A person's main task is called a **duty** (*funció*), never a "role": `role` is reserved for the permission roles (`volunteer`, `coordinator`).

**People are referenced by id** · Decided (2026-12-08)
- Shifts, filters, and "My shifts" refer to a person by their **id**, never by their name; the name is only for display. Two people can share a name, and a name can change.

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

These decisions touch things outside the design and need to be agreed with the team (and recorded in `AGENTS.md`, the data model, or an ADR) before implementation.

**Agreed (2026-12-08)** · recorded in [`docs/roadmap.md`](roadmap.md) (v0.3 shifts model) and in [`docs/permissions.md`](permissions.md):

- **Delegates:** an attribute of the user (`is_delegate`), not a third role. A delegate can be a volunteer or a coordinator, and being one doesn't change their permissions; delegates count for coverage and show the 🔑. Coordinators set it. If delegates ever need their own permissions, it becomes a role, with a migration and an ADR.
- **Coverage vs. capacity:** both, per shift. `capacity` is the maximum and blocks sign-ups when the shift is full; `min_volunteers` is the minimum (default 2). A shift is covered when it has at least `min_volunteers` people and at least one delegate.
- **Fixed slots vs. free times:** slot templates plus per-shift times. The shelter configures recurring slots (morning 10:00–12:30, afternoon 18:00–20:30, editable) and the coordinator generates the week from them. Each shift stores its own start and end.
- **Extra tasks:** free text in the shift's notes, not a predefined list. Coordinators write them when they edit the shift.
- **Contrast:** checked on 2026-12-08; the palette passes WCAG AA (see **Palette**).
- **Languages:** decided in [ADR 0008](adr/0008-internationalize-the-frontend-with-react-i18next.md) (accepted 2026-12-08): Catalan by default, with Spanish and English.

**Still open:**

- **Socialization:** free text, or a selection among the shelter's cats. A selection depends on cat records, which are Phase 2.
- **Main duty:** where it's stored and who sets it; to be decided later.
- **Mobile-first:** seven day columns don't fit at 360px. The adaptive view (one day per row) is now the default; the top of the page (navigation and header) still needs to be rethought for phones.

## Workflow

1. The design is done in Figma: in a Figma Design file using variables, components, and auto layout, or iterated in Figma Make.
2. Figma Make iterations are synced into `design/figma-make/` with the [`figma-to-code`](../.agents/skills/figma-to-code/SKILL.md) skill.
3. A screen or component is implemented in `frontend/` from its Figma link or from the synced prototype, with the same skill.
4. New tokens or components go through `tokens.css` and this document first, then into screens.
