---
name: adr
description: Create, supersede, or consult Architecture Decision Records (ADRs) in docs/adr/ using the Nygard template. Use when an architecture decision is made or changed (stack, a significant library, service structure, auth, deployment, data model), when someone asks to "document this decision" or "write an ADR", or before a change that might contradict a recorded decision.
---

# ADRs

ADRs live in `docs/adr/`. Template: `docs/adr/template.md` (Nygard: Title, Status, Context, Decision, Consequences). Written in English.

## Does it need an ADR?

Yes, if the decision changes the structure, an external interface, or a quality attribute (security, performance, cost), is expensive to reverse, or someone who wasn't in the conversation will ask "why is it like this?".

No, if it's small and reversible, already covered by a linter or AGENTS.md, or a temporary experiment. When in doubt, ask.

## Creating one

1. Read `docs/adr/README.md` and take the next free number (`ls docs/adr`).
2. Copy `template.md` to `docs/adr/NNNN-imperative-verb-phrase.md` (e.g. `0003-use-httponly-cookies-for-sessions.md`).
3. Fill it in:
   - **Context:** the real situation and the forces in tension (two-person team, local with Docker, prod on GCP, etc.). Date any figures that may change.
   - **Decision:** a single decision, in active voice, without hedging. If several come up, write one ADR each.
   - **Consequences:** what gets easier, what gets harder, and which new ADRs are now pending.
4. Status `Proposed`. It becomes `Accepted` when the person confirms it; don't accept it yourself.
5. Add the row to the index in `docs/adr/README.md`.

## Superseding one

Never rewrite an accepted ADR. Create a new one with `Supersedes [NNNN](...)` in its Status, and change the old one's Status to `Superseded by [MMMM](...)`. Update the index.

## Check before changing

Before changing architecture, the stack, or major dependencies, check the index. If the change contradicts an accepted ADR, flag it and propose superseding it instead of ignoring it.
