# 0009. Protect main with a GitHub ruleset

Date: 2026-12-08

## Status

Proposed

Supersedes [0002](0002-merge-changes-into-main-through-pull-requests.md)

## Context

- [ADR 0002](0002-merge-changes-into-main-through-pull-requests.md) made pull requests the only way into `main`. GitHub could not enforce it then: the repo was private, on a personal account on the Free plan, and both rulesets and classic branch protection returned 403. So the rule was enforced locally only: a `pre-push` hook, Claude Code deny rules, and `AGENTS.md`. Anyone who never enabled the hook, used `--no-verify`, or pushed from another tool could still update `main`.
- ADR 0002 rejected making the repo public because it would expose the code and internal docs. On 2026-12-08 the owner made the repo public anyway, after checking the history: gitleaks found no secrets in any commit, no `.env`, key, or Terraform state file was ever committed, and no Figma or board links are in the repo. Names removed from the docs are still in old commits, and commit metadata carries the authors' emails; we accepted that instead of rewriting `main`.
- Public repos get rulesets on the Free plan. ADR 0002 already said that once protection was available we would add a ruleset on `main` and record it by superseding ADR 0002.
- CI (`.github/workflows/ci.yml`) now runs on every PR to `main` with two jobs, `Backend` and `Repository checks`. `AGENTS.md` lets the author merge a code PR once those are green, so making them required checks costs nothing new.

Options considered:

1. **Keep local enforcement only.** It works when everyone sets up the hook, but it can be bypassed, and that gap is what ADR 0002 wanted to close.
2. **Classic branch protection.** It does the same job, but rulesets are GitHub's current mechanism, can be read by anyone with read access, and can target the default branch by name.
3. **A ruleset that also requires approvals on every PR.** It would block the author-merges-code-PRs flow from ADR 0002, which we want to keep.
4. **A ruleset that requires PRs, passing CI, and linear history, with no bypass.** Chosen.

## Decision

We will protect `main` with a GitHub ruleset ("Protect main", targeting the default branch, active, with no bypass actors, not even the repo owner), which:

- requires a pull request to update `main`, with zero required approvals and rebase as the only allowed merge method;
- requires the `Backend` and `Repository checks` CI jobs to pass, without requiring the branch to be up to date with `main` first;
- requires linear history;
- blocks force pushes and deletion of `main`.

Everything else in ADR 0002 stays: every change goes through a PR, code PRs can be merged by their author once CI is green, and guardrail PRs (the paths listed in `AGENTS.md`) and ADR PRs need the other person's approval, by agreement. The local `pre-push` hook and the Claude Code deny rules stay too, as an early error before GitHub rejects the push.

## Consequences

- Pushing to `main` from any tool now fails on GitHub, including the owner's, so the hook bypasses listed in ADR 0002 are closed.
- A PR with failing CI can't be merged, even by the repo owner. A broken CI check has to be fixed through a PR too, and if the checks themselves are broken there's no merge button to fall back on: the owner has to change the ruleset in the repo settings, which everyone can see.
- Renaming or splitting a CI job (`Backend`, `Repository checks`) changes its check name; the ruleset must be updated in the same PR, or every PR waits forever for a check that no longer runs. The same applies when frontend jobs are added and should be required.
- Status checks don't need the branch to be up to date with `main`, so two PRs that are green on their own can still break `main` together. The CI run on the push to `main` shows it afterwards. If that happens often, requiring up-to-date branches is a one-setting change.
- Pull requests opened with the default `GITHUB_TOKEN` don't trigger other workflows. When release-please ([ADR 0007](0007-version-apps-independently-with-release-please.md)) is set up, its release PRs will never get the required checks unless it runs with a GitHub App token or a personal access token.
- Approval for guardrail and ADR PRs is still an agreement, not enforced. A `CODEOWNERS` file for those paths with required code-owner review would enforce it ([ADR 0001](0001-record-architecture-decisions-in-reviewed-pull-requests.md) suggests it), but it would also need someone other than the author to approve every guardrail PR, so it is left for its own ADR.
- The repo is public: the code, the docs, the PRs, and every commit's author email can be read by anyone. Each person should use a GitHub `noreply` address as their commit email from now on.
