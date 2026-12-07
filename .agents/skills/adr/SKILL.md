---
name: adr
description: Triage, write, review, accept, supersede, or consult Architecture Decision Records (ADRs) in docs/adr/ using the Nygard template, through the project's pull-request workflow. Use when someone makes or changes an architecture decision (stack, a significant library, service structure, auth, deployment, data model, team process), asks to "document this decision" or "write an ADR", asks to review an ADR pull request, says an ADR was approved or rejected, or before a change that might contradict a recorded decision.
---

# ADRs

ADRs live in `docs/adr/`. Template: `docs/adr/template.md` (Nygard: Title, Status, Context, Decision, Consequences). Written in English. The workflow is in `docs/adr/README.md`; this skill is how an agent carries out each step.

Pushing a branch, opening a PR, posting a review, approving, and merging are visible to the other person: do each one only when the person you work with asks for it or confirms it.

Worktrees (`AGENTS.md` rule 8): asking for an ADR counts as asking to create its worktree (section 2.2). Remove it only as part of a merge the person asked for (section 6).

## 1. Triage: does it need an ADR?

When a decision comes up, give a verdict with a one-line reason before writing anything, and wait for the person to confirm.

- **Yes**, if it changes the structure, an external interface, a quality attribute (security, performance, cost), or how the team works; is expensive to reverse; or someone who wasn't in the conversation will ask "why is it like this?".
- **No**, if it's small and reversible, already covered by a linter or `AGENTS.md`, or a temporary experiment. Suggest where it goes instead (`AGENTS.md`, a code comment, nowhere).
- Several decisions in one conversation → one ADR each.

## 2. Write it (author)

1. Take the next free number, counting ADRs that are still in open PRs:
   ```bash
   ls docs/adr
   gh pr list --state open --search "ADR in:title"
   ```
2. Create a worktree and branch from `main`, following `AGENTS.md`:
   ```bash
   git fetch origin
   git worktree add ../cat-shelter-wt/adr-NNNN -b docs/adr-NNNN-<slug> origin/main
   ```
3. Copy `template.md` to `docs/adr/NNNN-imperative-verb-phrase.md` (e.g. `0003-use-httponly-cookies-for-sessions.md`) and fill it in:
   - **Date:** today; it is updated on acceptance.
   - **Status:** `Proposed`. Never set `Accepted` on your own.
   - **Context:** the real situation and the forces in tension (two-person team, local with Docker, prod on GCP, etc.), and the options considered with why they lost. Facts, not opinions. Date any figures that may change.
   - **Decision:** a single decision, in active voice, without hedging ("We will ...").
   - **Consequences:** what gets easier, what gets harder (there is always something), risks, and which ADRs are now pending.
4. Add the row to the index in `docs/adr/README.md` with status `Proposed`.
5. If the decision changes a convention, update `AGENTS.md` or the affected docs in the same PR.
6. Commit: `docs(adr): propose NNNN <short title>`.

## 3. Open the PR (author)

```bash
git push -u origin docs/adr-NNNN-<slug>
gh pr create --title "ADR NNNN: <Title>" --reviewer <other person's GitHub user> --body-file <file>
```

The reviewer is the other collaborator: `gh api repos/{owner}/{repo}/collaborators --jq '.[].login'`, minus yourself (`gh api user --jq .login`). Body:

```markdown
## Decision

<The decision in one or two sentences.>

ADR: docs/adr/NNNN-<slug>.md

## Why now

<What triggered it.>

## Review

Review with the `adr` skill (section "Review an ADR PR"). Once you approve, the author adds the `Accepted` commit and merges.
```

## 4. Review an ADR PR (reviewer)

```bash
gh pr view <PR>
gh pr diff <PR>
```

Check, and report each problem with the line it refers to:

- It deserves an ADR (section 1), and it is one decision only.
- Context states facts and real forces, and names the options considered.
- Decision is in active voice, unhedged, and matches the title.
- Consequences include real downsides, not only benefits.
- It doesn't contradict an accepted ADR (check the index); if it does, it must supersede it explicitly.
- It is consistent with `AGENTS.md`, and the PR updates `AGENTS.md`/docs if it changes a convention.
- File name, number, status `Proposed`, index row, English.

Give the person your draft review and a recommendation (approve / request changes / reject). Post it only when they say so, with `gh pr review <PR> --comment|--request-changes --body-file <file>`. Approving (`gh pr review <PR> --approve`) and rejecting are the person's decision: do them only when they explicitly tell you to.

To reject the decision itself (not just ask for changes), post `--request-changes` with a body that starts with `Reject: <reason>`. The author then records it as `Rejected` (section 5).

Changes requested → the author pushes new commits to the same branch, so the reviewer can see what changed. No force-push, except a conflict rebase (next section).

### Conflicts with `main` (author)

If the PR conflicts with `main` (`gh pr view <PR> --json mergeable` is `CONFLICTING`), rebase onto it: `git fetch origin && git rebase origin/main && git push --force-with-lease`. This is the only force-push allowed on an ADR branch. Don't merge `origin/main` into the branch: rebase and merge can't replay a conflict resolution kept in a merge commit. If there's no conflict, don't rebase: `gh pr merge --rebase` handles a `main` that moved.

A conflict resolution is new content, so the reviewer must see it:

- **Before approval:** resolve the conflict as soon as it appears, so the reviewer approves the final text. In the PR, say which files conflicted and how you resolved them.
- **After approval:** resolve it the same way, say so in the PR, and ask the reviewer to look again (`gh pr edit <PR> --add-reviewer <user>`). GitHub keeps the old approval after a force-push, but it doesn't count: wait for a new approval on the rebased commit before section 5.

## 5. Accept or reject (author, after the review)

Only after one of these:

- **Accepted:** `reviewDecision` is `APPROVED` and the latest approval was made on the PR's current head commit. An approval of an earlier commit (for example, from before a conflict rebase) doesn't count. Check it by commit, not by time, and before step 2, because the acceptance commit moves the head:
  ```bash
  gh pr view <PR> --json reviewDecision,headRefOid --jq '.reviewDecision + " " + .headRefOid'
  gh api repos/{owner}/{repo}/pulls/<PR>/reviews --jq '[.[] | select(.state == "APPROVED")] | last | .commit_id'
  ```
  The two commit ids must match.
- **Rejected:** the reviewer requested changes with a review starting with `Reject: <reason>`, or the author drops the decision.

1. Check that the PR doesn't conflict with `main`. If it does, stop: follow "Conflicts with `main`" in section 4, which needs a new approval before you continue.
2. The last commit changes only:
   - **Status:** `Accepted` (or `Rejected`).
   - **Date:** today.
   - **Index row** in `docs/adr/README.md`.
   - On rejection, the reason, quoted in the ADR's Context or Consequences.
   - If it supersedes an ADR, that ADR's Status (`Superseded by [MMMM](...)`) and index row.
3. Commit `docs(adr): accept NNNN` (or `docs(adr): reject NNNN`) and push.

## 6. Merge (author)

If the PR conflicts with `main` after step 5.3 (another ADR merged in between: the index row is the usual spot), go back to "Conflicts with `main`" in section 4. Keep the acceptance commit last when you rebase, and merge only after a new approval on the rebased commit.

Rebase and merge, so the acceptance commit stays as the last commit in `main`. From the main checkout:

```bash
git worktree remove ../cat-shelter-wt/adr-NNNN
gh pr merge <PR> --rebase --delete-branch
git pull --ff-only origin main
```

## Superseding one

Never rewrite an accepted ADR. Write a new one (same workflow) with `Supersedes [NNNN](...)` in its Status. In its acceptance commit, change the old one's Status to `Superseded by [MMMM](...)` and update both index rows.

## Check before changing

Before changing architecture, the stack, major dependencies, or the team's process, check the index. If the change contradicts an accepted ADR, flag it and propose superseding it instead of ignoring it.
