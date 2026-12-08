# 0011. Style the frontend with Tailwind CSS fed by design tokens

Date: 2026-12-08

## Status

Accepted

## Context

- `docs/design.md` already says that design tokens are CSS custom properties in `frontend/src/styles/tokens.css` and that components use tokens only: no hex colors, raw pixel sizes, or font names inside components. It leaves the styling approach open ("Tailwind theme fed by these tokens vs. CSS Modules") for an ADR in the design-system task.
- The screens are being designed in Figma Make, and its code is kept in `design/figma-make/` as a reference to port from. Figma Make generates **Tailwind CSS v4**: utility classes in the JSX, plus an `@theme` block in `index.css`. In the export of 2026-12-08, every color is a named theme variable (35 of them, such as `--color-status-covered-bg`), and no hex value is left inside components. Sizes are not there yet: components still use arbitrary values such as `max-w-[1800px]`, `min-w-[938px]`, `sm:text-[42px]`, and `max-h-[90dvh]`.
- `frontend/` doesn't exist yet, so nothing has to be migrated: the choice only decides how the first screens are written.
- The app is mobile-first and must meet WCAG 2.1 AA (`docs/design.md`). It is maintained by a two-person team that also owns the backend, so less styling code to write and review matters.
- Tailwind v4 defines its theme as CSS custom properties in an `@theme` block, and generates utilities from them by namespace (`--color-*` → `bg-*`, `text-*`, `border-*`; `--font-*`, `--text-*`, `--leading-*`, `--spacing-*`, `--radius-*`, `--shadow-*`, `--breakpoint-*`). Its build runs as a Vite plugin (`@tailwindcss/vite`) and ships only the classes the code uses.

Options considered:

1. **Tailwind CSS v4 with our tokens as its theme.** The prototype's markup and classes port almost as they are, and the theme is the token file itself. Downsides: long class strings in the JSX, a dependency whose major versions have broken compatibility (v3 → v4), and class names that TypeScript doesn't check.
2. **CSS Modules using the same tokens as `var(--…)`.** No dependency (Vite supports them), and the markup stays short. But porting a Figma Make screen means rewriting every utility class into a stylesheet by hand, at every iteration, and the responsive and state variants (`sm:`, `hover:`, `focus-visible:`) become media queries and selectors to write ourselves.
3. **CSS-in-JS** (styled-components, Emotion, vanilla-extract): typed styles next to the component, but either a runtime cost or another build plugin, and the same rewrite of the prototype as option 2.
4. **A component library** (MUI, Chakra, Mantine): ready-made accessible components, but its own visual language to override for our design, a large dependency, and the prototype doesn't use it.

## Decision

We will style the frontend with **Tailwind CSS v4**, using our **design tokens as its theme**.

- **Tokens:** `frontend/src/styles/tokens.css` holds the tokens in a Tailwind `@theme` block, named after the Figma variable paths with Tailwind's namespaces (`--color-*`, `--font-*`, `--text-*`, `--leading-*`, `--spacing-*`, `--radius-*`, `--shadow-*`, `--breakpoint-*`). It is the only place where raw values (hex colors, font names, sizes) are written. Semantic tokens (`--color-surface`, `--color-status-covered-bg`) reference palette tokens, and components prefer semantic tokens.
- **Only our colors and fonts:** the theme resets Tailwind's default colors and fonts (`--color-*: initial`, `--font-*: initial`), so a class such as `bg-red-500` doesn't exist. The reset also removes `white` and `black`, so they are defined as our own palette tokens (`--color-white`, `--color-black`, which keep opacity modifiers such as `bg-black/50` working), and components prefer semantic tokens over them (`--color-surface`, `--color-on-brand`). Spacing, type sizes, radii, and shadows start from Tailwind's default scale until the design defines its own, which then replaces it in `tokens.css`.
- **No arbitrary values in components:** no `bg-[#fce3ce]`, `p-[13px]`, or `font-['Manrope']`. A value the theme doesn't have becomes a token first. Lint enforces this in CI; the exact tool is chosen when `frontend/` is scaffolded.
- **Reuse through components, not CSS classes:** repeated class combinations become React components in `frontend/src/components/` (such as `<Button variant="primary">`), not `@apply` classes. `@apply` and plain CSS are limited to base styles (`body`, focus rings, forced-colors fallbacks).
- **Color names don't repeat a utility name:** a color token never contains a `text-`, `bg-`, or `border-` segment, because Tailwind prefixes it with one (`--color-text-muted` would give `text-text-muted`); use names such as `--color-muted` or `--color-ink`.
- **Fonts are self-hosted:** font files are served from the app, not loaded from Google Fonts, so no request with the user's IP goes to a third party.
- **Dependencies:** `tailwindcss` and `@tailwindcss/vite`, as dev dependencies of `frontend/`.

## Consequences

- Porting a Figma Make screen is mostly mapping its theme variables to our token names and replacing its markup with our components; the layout and responsive classes carry over.
- The token file serves both Tailwind and plain CSS (`var(--color-…)`), so a value changes in one place, and dark mode, if added, only redefines semantic tokens. Breakpoints are the exception: `var()` doesn't work in media queries, so they are only used through Tailwind's variants (`sm:`, `md:`) or `@media (width >= theme(--breakpoint-md))` in CSS that Tailwind processes.
- The default-color reset and the lint rule make it hard to bypass tokens by accident.
- Class strings in the JSX get long and are harder to read than a stylesheet, and a typo in a class name fails silently (no style) instead of at compile time.
- We depend on Tailwind's release cycle: a future major version may need a migration like v3 → v4 did.
- Figma Make may generate arbitrary values or new theme names in later iterations; porting has to map them to tokens, not copy them.
- Fonts are self-hosted, so the app sends no font requests (and no user IPs) to third parties; porting a Figma Make screen includes adding the files of any new font it uses.
- The token prefix for spacing in `docs/design.md` changes from `--space-*` to Tailwind's `--spacing-*`.
- Pending: the lint tool that rejects arbitrary values and unknown classes (when `frontend/` is scaffolded), and whether a helper for class variants is worth a dependency once there are base components with several variants.
