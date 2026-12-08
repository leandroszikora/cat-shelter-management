# 0008. Internationalize the frontend with react-i18next and per-language JSON files

Date: 2026-12-08

## Status

Proposed

## Context

- `AGENTS.md` says the UI languages are still to be decided and that the frontend must not hardcode a language choice before that. The roadmap left i18n for Phase 1.
- The first design iteration (Figma Make prototype, see `docs/design.md`) is already trilingual: **Catalan** is the default and the language selector offers **Català → Castellano → English**. The volunteers are mostly Catalan and Spanish speakers, and some speak neither. Adding languages after the screens are built means going back through every component to pull out its text, so the decision is needed before the first screens land in `frontend/`.
- The prototype manages its texts in a `translations.ts` file that maps each English string to a `[Spanish, Catalan]` tuple. That works for a demo, but:
  - The English text is the key, so editing it loses its translations.
  - Languages are identified by their position in the tuple, so adding one means touching every entry.
  - There are no plurals or interpolated values ("9/14 shifts covered", "1 person / 5 people").
  - Nothing detects a missing translation.
- [ADR 0006](0006-design-the-http-api-as-resource-oriented-rest.md) already keeps the API language-neutral: it returns codes (statuses, error `code`s), and the frontend picks the message to show in the UI's language.
- The UI has a few hundred fixed strings that change rarely. A few domain terms ("delegate", "shift", "socialization") must always be translated the same way.
- Two-person team; the frontend is React + TypeScript + Vite (`AGENTS.md`).

Options considered for the library:

1. **react-i18next** (on top of i18next): the most widely used React i18n library. Plurals through the browser's `Intl.PluralRules`, interpolation, a fallback language, language detection plugins, and TypeScript typing of keys.
2. **FormatJS / react-intl**: full ICU MessageFormat, which is more powerful for complex grammar but has a steeper syntax for whoever writes the translations. Nothing in our texts needs more than plurals and interpolation.
3. **Lingui**: compact and extracts messages from the source code, but it needs a compile step and a Babel/SWC macro in the Vite build, and has a smaller community.
4. **Our own helper** (like the prototype's `translations.ts`): no dependency, but we would rewrite plurals, fallback, detection, and missing-key checks ourselves.

Options considered for producing the translations:

1. **Translations written and reviewed by people, stored in the repo.** Free, instant, works offline, sends nothing to third parties, and can be checked by a test before merging.
2. **Machine translation at runtime** (a translation API or an LLM called when a screen renders): no translation files to maintain, but every screen waits on an external service and fails without it, it costs per use and needs an API key, domain terms come out inconsistent, user data would be sent to a third party, and the result can't be reviewed or tested in advance.

## Decision

We will internationalize the frontend with **react-i18next**, with the UI texts written in **one JSON file per language** in the repo, reviewed by people. We will not translate the UI at runtime with machine translation.

**Languages**

- v0 ships **Catalan (`ca`), Spanish (`es`), and English (`en`)**. Catalan is the default language.
- If a key is missing in the active language, the text falls back to the language its users are most likely to understand: **English → Spanish → Catalan**, **Spanish → Catalan**. Catalan has no fallback. This is i18next's per-language `fallbackLng` setting.
- The selector lists them as **Català → Castellano → English**, each language's name written in that language.

**Files and keys**

- One file per language: `frontend/src/locales/ca.json`, `es.json`, `en.json`. All three are bundled with the app (no loading over the network).
- Keys are **semantic and stable**, grouped by area in nested objects: `tabs.schedule`, `summary.coverage`, `shift.status.covered`. A key never contains the text itself, so a text can change without touching code.
- Values use i18next's interpolation (`"{{covered}}/{{total}} torns coberts"`) and plural suffixes (`_one`, `_other`, as the language's plural rules require).
- Keys are typed in TypeScript from `ca.json`, so a call with a key that doesn't exist fails to compile.

**In components**

- Components never contain UI text: they get it with `t("key")` from `useTranslation()`.
- API values that are codes (shift status, time slot, error `code` per ADR 0006) are turned into text in the frontend: `t(\`shift.status.${status}\`)`, `t(\`errors.${code}\`)`.
- Dates, weekday and month names, times, and numbers are not in the JSON files. They are formatted with the browser's `Intl` APIs in the active language, in the shelter's time zone (`GET /settings`).

**Choosing the language**, first match wins:

1. The language saved in the **user's profile**, once they are logged in and have chosen one. It follows them across devices.
2. The language chosen earlier **in this browser** (kept in `localStorage`), so the login page already shows it.
3. The **device's languages** (`navigator.languages`, in the user's order of preference): the first one that is `ca`, `es`, or `en`, matching on the base language (`es-AR` → `es`).
4. **Catalan.**

Changing the language in the selector re-renders the UI at once, saves the choice in the browser, and, if the user is logged in, saves it in their profile.

This order is implemented as **our own small function**, with a test for each step, instead of the `i18next-browser-languagedetector` plugin: the plugin can't read the language from our profile API, so we would write that step anyway, and the browser and device steps are a few lines.

**Adding and checking texts**

- A new text is added to the **three** files in the same PR as the screen that uses it. A first draft may be machine- or agent-written.
- **Every new or changed translation is reviewed before the PR is merged** by someone who speaks the language:
  - **The PR's author may review the translations in a language they speak.** Otherwise, another team member who speaks it does.
  - The PR description lists the keys reviewed, in which languages, and by whom.
  - If no reviewer is available for a language, the PR waits; it is not merged with unreviewed translations.
- A Vitest test fails if the three files don't have exactly the same keys, or if any value is empty, so a PR can't leave a language with missing or blank texts.
- A key missing at runtime (which the test makes rare) uses the fallback chain above instead of showing the key.

## Consequences

- Adding a screen means adding its keys to three files, which is slower than writing text inline, and the test makes it mandatory.
- Every PR with new or changed texts needs a translation review for each language before it can be merged. Today both engineers speak Catalan, Spanish, and English, so the author can usually review their own translations and frontend PRs don't need the other engineer just for texts. If that stops being true for a language (a new team member, a new language), PRs with texts in it wait for a reviewer, so the team has to keep one for each language it ships (or bring one in, for example a shelter volunteer).
- Changing or fixing a text is a one-line JSON change, without touching components. Adding a language later is a new JSON file plus an entry in the selector.
- Two new frontend dependencies: `i18next` (the translation engine) and `react-i18next` (its React bindings). Language detection is our own code, so it has to be maintained and tested by us.
- The UI works offline and costs nothing per use; no UI text is sent to a third party.
- Many people in Catalonia have their phones in Spanish, so on their first visit they will see Spanish (step 3). Once they choose Catalan it is saved and doesn't happen again. Removing step 3 would make Catalan the first language for everyone, at the cost of non-Catalan speakers changing it by hand.
- The users model needs a nullable `preferred_language` (`ca` | `es` | `en`), returned by `GET /users/me` and editable by every user with `PATCH /users/me`, limited to that field (new row in [`docs/permissions.md`](../permissions.md); ADR 0006 only listed `PATCH /users/me/password` for `me`). That belongs to the users model and API tasks; until it exists, steps 2–4 apply.
- Text written by users (shift notes, comments) is not translated. If that is ever needed, runtime machine translation for user content is a separate decision.
- Emails and other text generated by the backend (Phase 1 notifications) are out of scope: they will need their own i18n in the API, using the same `preferred_language`. That is a pending decision for the notifications task.
- `AGENTS.md`, `docs/design.md`, and the `figma-to-code` skill stop saying that the UI languages are undecided, and the roadmap moves i18n from Phase 1 into v0.
