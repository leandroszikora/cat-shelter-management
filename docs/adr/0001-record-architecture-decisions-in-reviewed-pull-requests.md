# 0001. Record architecture decisions in reviewed pull requests

Date: 2026-12-07

## Status

Proposed

## Context

- Two engineers build the project, each with their own coding agent (Claude Code, Antigravity). Most decisions come up in a conversation between one person and their agent. The other person isn't there, and the reasoning is lost when that conversation ends.
- For now we push straight to `main`, without pull requests (see `AGENTS.md`). That's fine for small, reversible code changes. It doesn't work for a decision that binds both of us: one person could record it alone and the other would only find out afterwards.
- We already chose to write ADRs with Michael Nygard's template in `docs/adr/`, with a shared `adr` skill so every agent writes them the same way. What isn't defined yet is when an ADR is needed, who reviews it, and when it counts as accepted.
- Agents write quickly and confidently. Without a check, they could create too many ADRs, accept them on their own, or skip the alternatives.

Options considered:

1. **Push ADRs straight to `main` like everything else.** Fast, but it gives no review and no place to discuss before the decision is recorded as made.
2. **Discuss outside the repo (chat, a call), then write the ADR.** The discussion is lost, and there's no clear moment when the decision is accepted.
3. **One pull request per ADR, reviewed by the other person.** Slower, but the discussion stays next to the document, and accepting it is an explicit act that git records.

## Decision

We will record every ADR through its own pull request. The rules below are the decision; `docs/adr/README.md` and the `adr` skill describe the procedure that carries them out, and can change as long as they keep these rules. Changing a rule takes a new ADR that supersedes this one.

- When a decision comes up, the agent first says whether it deserves an ADR, and the person confirms.
- The agent writes the ADR with the `adr` skill, on its own branch and worktree, with status `Proposed`, and opens a PR titled `ADR NNNN: <title>`.
- The other person reviews the PR with their own agent. Changes are new commits on the same branch.
- Once the reviewer approves, the last commit of the PR changes only the status to `Accepted`. If the reviewer rejects the decision instead, the last commit sets `Rejected` and records the reason. Either way, the PR is merged with rebase and merge, so that commit stays in `main`.
- An agent never marks an ADR `Accepted` before the reviewer has approved the PR.

Whatever rule applies to other changes, an ADR pull request is only merged after the other person approves it.

## Consequences

- Every decision gets a second person and a second agent looking at it before it binds the team. The discussion stays in the PR, linked to the document.
- `git log` shows when each decision was accepted and by whose commit.
- Approval before merging is an agreement between people and agents: we don't merge an ADR PR without it, but GitHub doesn't enforce it, because `main` has no branch protection on the current plan. The risk is a `Proposed` ADR, or one nobody approved, reaching `main` by mistake. If the repo gets branch protection, a `CODEOWNERS` entry for `docs/adr/` with required code-owner review would enforce approval for ADR PRs only.
- Decisions get slower: a decision waits until the other person reviews it. Code that depends on it can't be merged into `main` until then, so a pending ADR can block work. If reviews get slow, we need to agree on an expected response time.
- Two ADR PRs open at the same time could take the same number or conflict on the index. The skill counts open PRs when picking a number, and the second PR to merge rebases.
- The process requires `gh` (GitHub CLI) with access to the repo for every agent that writes or reviews ADRs.
- How other changes reach `main` is a separate decision with its own ADR. Whatever it says, ADR pull requests still need the other person's approval.
