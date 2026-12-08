# 0002. Merge changes into main through pull requests

Date: 2026-12-07

## Status

Superseded by [0009](0009-protect-main-with-a-github-ruleset.md)

## Context

- Until now we pushed straight to `main` (see `AGENTS.md` before this ADR). Both engineers work with their own agent, often in parallel sessions and worktrees on the same machine. On the day this ADR was written, two agents committed and pushed to the same `main` checkout within minutes of each other. It worked out, but only by luck.
- ADRs already go through reviewed pull requests ([ADR 0001](0001-record-architecture-decisions-in-reviewed-pull-requests.md)). Code didn't, so `main` could change with no PR to look back at.
- We want GitHub to enforce "only pull requests into `main`". On 2026-12-07 the repo is private and owned by a personal account on the Free plan, and GitHub returns 403 for both rulesets and classic branch protection ("Upgrade to GitHub Pro or make this repository public").

Options considered:

1. **Upgrade the owner account to GitHub Pro** and add a ruleset on `main`. This is real enforcement, but it's a recurring cost we don't want to commit to yet.
2. **Make the repo public** to get branch protection for free. That would expose code and internal docs; rejected.
3. **Keep pushing to `main`** and rely on discipline. Nothing would stop an agent from doing it.
4. **Require pull requests by convention, enforced locally.** A versioned `pre-push` hook rejects pushes to `main`, and Claude Code's project settings deny those commands. It costs nothing, but it can be bypassed.

## Decision

We will merge every change into `main` through a pull request, and nobody pushes to `main` directly.

- PRs are merged with rebase and merge.
- Code PRs can be merged by their author once lint and tests are green. Review is optional.
- PRs that touch the guardrails need the other person's approval before merging, like ADR PRs (ADR 0001): `AGENTS.md`, `CLAUDE.md`, `.agents/skills/`, `.claude/settings.json`, `.githooks/`, `docs/adr/`, and Alembic migrations (`services/api/migrations/`). Changing them binds both engineers, so one person must not change them alone.
- Until GitHub can enforce it, we enforce it locally:
  - `.githooks/pre-push` rejects any push that updates or deletes `main`. Each clone enables it with `git config core.hooksPath .githooks`.
  - `.claude/settings.json` denies Claude Code the common forms of pushing to `main` (`origin main`, `+main`, `<ref>:main`, also with `git -C`), `--no-verify` pushes, and changing `core.hooksPath`. These patterns only cover the obvious forms: a bare `git push` while on `main` can't be matched, so **the hook is the real barrier**.
  - `AGENTS.md` tells every agent never to push to `main` or bypass the hook.
- When the repo gets branch protection (a paid plan or an organization plan), we will add a ruleset on `main` requiring pull requests and blocking force pushes and deletion, and record it by superseding this ADR.

## Consequences

- Every change to `main` has a PR to look back at, and two parallel sessions can no longer overwrite `main` from the same checkout.
- The worktree flow ends with `gh pr create` and `gh pr merge` instead of a local fast-forward merge and push.
- Small fixes take a few more steps (branch, PR, merge).
- The protection is local and can be bypassed: someone who never enables the hook, uses `--no-verify`, or pushes from another tool (an IDE, the GitHub web editor) can still update `main`. GitHub's own "merge" button and `gh pr merge` are unaffected, which is intended.
- Antigravity has no equivalent of the Claude Code deny rules: for it we rely on the hook and on `AGENTS.md`.
- Without required reviews, a code PR outside the guardrail paths is only as good as its author's checks. If that proves too weak, requiring approval for every PR is a new ADR.
- The guardrail list has to be kept up to date by hand: a new file that changes how agents or the team work belongs on it.
- CI (planned for v0.1) will run on these PRs; until then, "green" means lint and tests run locally.
- Follow-up for the CI task: a workflow on `push` to `main` that flags commits not coming from a merged PR. It doesn't prevent the bypasses above (no hook, web editor, another tool), but it makes them visible.
