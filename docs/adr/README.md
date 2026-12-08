# Architecture Decision Records

The project's architecture decisions, using [Michael Nygard's template](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions): **Title, Status, Context, Decision, Consequences**. Template: [template.md](template.md).

## Conventions

- One file per decision: `NNNN-imperative-verb-phrase.md`, lowercase with dashes (e.g. `0001-use-modular-backend.md`).
- Statuses: `Proposed` → `Accepted` / `Rejected`; later `Deprecated` or `Superseded by NNNN`.
- An accepted ADR is never rewritten. If the decision changes, write a new one and mark the old one `Superseded by [NNNN](...)`.
- Writing and reviewing them with an agent: [`.agents/skills/adr`](../../.agents/skills/adr/SKILL.md) skill.

## Workflow

Every ADR goes through its own pull request, and that pull request is only merged after the other person approves it. This section is the procedure; the binding rules are in [ADR 0001](0001-record-architecture-decisions-in-reviewed-pull-requests.md), and a change here must not contradict them.

1. **Decide.** One of the engineers makes a decision, usually while working with their agent.
2. **Triage.** The agent says whether the decision deserves an ADR, and why (criteria in the skill). The person confirms. If it doesn't, it goes in `AGENTS.md` or nowhere.
3. **Write.** In its own worktree and branch (`docs/adr-NNNN-<slug>`), the agent writes the ADR with the `adr` skill, status `Proposed`, and adds it to the index. Commit: `docs(adr): propose NNNN <short title>`.
4. **Open the PR.** Title `ADR NNNN: <title>`, with the other person as reviewer.
5. **Review.** The reviewer reviews the PR with their own agent. Changes are pushed as new commits on the same branch. The discussion stays in the PR, so the reasoning is kept. If the PR conflicts with `main`, the author rebases and explains the resolution in the PR before asking for approval; a conflict resolved after approval needs a new approval before the PR goes on.
6. **Accept or reject.** Once the reviewer approves the PR, the author adds **one last commit** that only sets the status to `Accepted`, the date to the acceptance date, and updates the index row: `docs(adr): accept NNNN`. To reject the decision, the reviewer requests changes with a review that starts with `Reject: <reason>` (or the author drops it). The last commit then sets `Rejected` instead and quotes the reason in the ADR (`docs(adr): reject NNNN`), and the PR is still merged, so the record of what we chose not to do is kept.
7. **Merge.** The author merges with **rebase and merge**, which keeps the individual commits so the acceptance commit stays visible in `main`. Then the branch and the worktree are removed.

Code that depends on a decision is not merged into `main` while its ADR is still `Proposed`.

## Index

| No. | Decision | Status |
|---|---|---|
| [0001](0001-record-architecture-decisions-in-reviewed-pull-requests.md) | Record architecture decisions in reviewed pull requests | Accepted |
| [0002](0002-merge-changes-into-main-through-pull-requests.md) | Merge changes into main through pull requests | Superseded by [0009](0009-protect-main-with-a-github-ruleset.md) |
| [0003](0003-use-modular-backend.md) | Use a modular backend split by domain | Accepted |
| [0006](0006-design-the-http-api-as-resource-oriented-rest.md) | Design the HTTP API as resource-oriented REST with Pydantic DTOs | Accepted |
| [0007](0007-version-apps-independently-with-release-please.md) | Version the apps independently with release-please | Accepted |
| [0008](0008-internationalize-the-frontend-with-react-i18next.md) | Internationalize the frontend with react-i18next and per-language JSON files | Accepted |
| [0009](0009-protect-main-with-a-github-ruleset.md) | Protect main with a GitHub ruleset | Accepted |
| [0010](0010-require-approval-on-guardrails-with-codeowners.md) | Require approval on guardrails with CODEOWNERS | Accepted |
| [0011](0011-style-the-frontend-with-tailwind-and-design-tokens.md) | Style the frontend with Tailwind CSS fed by design tokens | Accepted |
