# 0010. Require approval on guardrails with CODEOWNERS

Date: 2026-12-08

## Status

Accepted

## Context

- [ADR 0001](0001-record-architecture-decisions-in-reviewed-pull-requests.md) and [ADR 0002](0002-merge-changes-into-main-through-pull-requests.md), whose rules [ADR 0009](0009-protect-main-with-a-github-ruleset.md) carries forward, say that ADR PRs and guardrail PRs need the other engineer's approval before they are merged. The guardrail paths are listed in `AGENTS.md`: `AGENTS.md`, `CLAUDE.md`, `.agents/skills/`, `.claude/settings.json`, `.githooks/`, `.github/`, `.pre-commit-config.yaml`, `docs/adr/`, and the Alembic folder (`services/api/migrations/`, which also holds `env.py` and the revision template).
- So far that approval has been an agreement only. The "Protect main" ruleset ([ADR 0009](0009-protect-main-with-a-github-ruleset.md)) requires a PR and green CI, but zero approvals, so either engineer can merge a guardrail PR alone. ADR 0009 left enforcing this with `CODEOWNERS` for its own ADR.
- Code PRs must keep working as they do now: the author merges once CI is green, with no review needed.
- The ADR workflow adds an `Accepted` commit after the approval and merges right after it, without asking for a new review.
- On 2026-12-08 the repo has two collaborators, the owner (admin) and the other engineer (write). GitHub only accepts code owners who have write access, and never counts a PR author's own approval.

Options considered:

1. **Keep it as an agreement.** It costs nothing, but nothing stops a guardrail PR from being merged by mistake, by either person or by an agent.
2. **Require one approval on every PR** in the ruleset. It enforces guardrails, but it also blocks every code PR on a review, which ADR 0002 chose not to do.
3. **A `CODEOWNERS` file listing both engineers on the guardrail paths, plus "require review from code owners" in the ruleset.** Only PRs that touch those paths need an approval, and since the author's own approval doesn't count, it has to come from the other engineer. Chosen.

## Decision

We will add `.github/CODEOWNERS` listing both engineers as owners of every guardrail path, and turn on "Require review from Code Owners" in the "Protect main" ruleset, keeping zero required approvals for other PRs.

- A PR that touches a guardrail path can only be merged after the other engineer approves it.
- Approvals are not dismissed when new commits are pushed, and the last push doesn't need its own approval, so the ADR `Accepted` commit can still follow the approval. The rule that a conflict resolved after approval needs a new approval stays an agreement.
- The ruleset also has "Require an additional approval for unattributed Copilot pull requests" (`require_extra_approval_for_unattributed_changes`), which GitHub turns on by default. It doesn't change this flow: it only applies to pull requests that Copilot opens under its own identity rather than on behalf of a person, and it has no effect while the ruleset requires zero approvals. Our PRs, including those an agent opens with `gh`, are opened by a person's account. We leave it on.
- `CODEOWNERS` and the guardrail list in `AGENTS.md` change together, in the same PR.
- The ruleset setting is turned on right after this ADR is merged, so that the file and the rule arrive together. Then we check it with a throwaway PR that touches a guardrail path: it must show "Review required" for the author, and the other engineer's approval must unblock it. The result is noted in this ADR's PR, and the throwaway PR is closed without merging.

## Consequences

- Guardrail and ADR PRs can no longer be merged without the other engineer, whoever opens them, including agents and the repo owner.
- Code PRs that don't touch a guardrail path are unaffected.
- If one engineer is away, guardrail changes wait. The only way around it is for the owner to change the ruleset in the repo settings, which everyone can see.
- Dependabot PRs that update GitHub Actions touch `.github/workflows/`, so they now need an approval too. That matches the list in `AGENTS.md`, which already counts `.github/` as a guardrail, but it adds review work.
- `CODEOWNERS` holds GitHub handles. Rule 10 in `AGENTS.md` allows them where a tool requires them, so this is the one place where they appear.
- A new team member has to be added to `CODEOWNERS`, or they can't approve guardrail PRs. Someone who leaves must be removed, or guardrail PRs can wait on a person who no longer reviews.
- `CODEOWNERS` is itself under `.github/`, so changing who owns the guardrails needs the other engineer's approval too.
- Because the approval isn't dismissed on push, a commit pushed after the approval isn't checked by GitHub. The workflow relies on authors only adding the `Accepted` commit, and on re-requesting review after anything else.
