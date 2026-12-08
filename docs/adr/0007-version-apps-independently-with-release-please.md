# 0007. Version the apps independently with release-please

Date: 2026-12-08

## Status

Proposed

## Context

- The repo holds two deployable apps: the backend (`services/api`, Python, `pyproject.toml` at version `0.1.0`) and the frontend (`frontend/`, React + TypeScript, `package.json`, not scaffolded yet). Each engineer often works on one of them, and they will be deployed as separate services, so they change and ship at different speeds.
- Commits already follow Conventional Commits scoped by layer (`feat(api)`, `fix(frontend)`, `chore(infra)`, `docs`), but nothing checks the format, and no version has been bumped yet.
- We want versions bumped by the CI/CD pipeline, never by hand, so a version always matches what the commits say and nobody forgets a bump or a changelog entry.
- Every change reaches `main` through a pull request, merged with rebase and merge ([ADR 0002](0002-merge-changes-into-main-through-pull-requests.md)). On the Free plan GitHub has no branch protection for this private repo, so the rule is enforced only by a local `pre-push` hook, which does not run in CI. A tool that pushes to `main` from CI would still work today, but it would break ADR 0002, and it would stop working the day a ruleset is added.
- CI runs on GitHub Actions with actions pinned by commit SHA. Pull requests created with the workflow's default `GITHUB_TOKEN` do not trigger other workflows, so a release pull request opened that way would skip CI.
- `services/api/uv.lock` records the API's own version, and CI runs `uv sync --locked`, which fails if `pyproject.toml` and `uv.lock` disagree.

### Version scheme

- **SemVer for the API** is not in question: the HTTP API under `/api/v1` is a contract with a consumer (the frontend), and a breaking change has a clear meaning.
- **SemVer for the frontend** is weaker, because nothing consumes it programmatically. Against it: "breaking change" has no API consumer, users never see the number, and a commit SHA or build number is enough to trace a deployment. For it: one rule and one tool for both apps; Conventional Commits already give the signal; patch vs minor tells coordinators whether a release only fixes things or adds features; and a meaningful major can be defined (see Decision). We found no strong argument against it.
- **CalVer** (e.g. `2026.12.1`) says when a release happened, not what changed, and release-please (below) does not support it.
- **Build numbers or SHAs only** lose the per-version changelog and the fix/feature signal.

### Tools considered (docs read on 2026-12-08)

1. **release-please** (googleapis, v17.12.0; action v5.0.0). Manifest mode releases several packages from one repo, each with its own `CHANGELOG.md` in its folder and its own tag, `<component>-v<version>` by default. The `python` type updates `pyproject.toml`, the `node` type updates `package.json` and `package-lock.json`, and `extra-files` can update any TOML or JSON field. Commits are assigned to a package by the paths they touch. It keeps a release pull request open, and only after that pull request is merged does it tag and create the GitHub Release. It never pushes to `main`. It recommends squash merges but supports the others.
2. **python-semantic-release** (v10.7.0). Monorepo support since v10.4, with one config per package, and its docs say it is not complete. It updates `package.json` only through a regex. Its GitHub Action commits and pushes the version bump to the branch it runs on, which here is `main`.
3. **commitizen**. One `.cz.toml` per app with its own `tag_format`. It does not filter commits by path (the monorepo guide suggests filtering by message). Its action commits and pushes the bump to `main` by default.
4. **semantic-release** (v26). The core does not support monorepos: that needs third-party plugins, and some of them are now maintained "on a leftover basis". Python support only goes through an `exec` plugin. Committing the bump needs `@semantic-release/git`, which pushes to `main` and whose own README discourages it.
5. **changesets**. A release pull request model, but it versions from changeset files rather than Conventional Commits, and it supports only JavaScript packages.
6. **knope**. A release pull request model with Conventional Commits and multi-package support, but a much smaller community, and `pyproject.toml` support was not confirmed.

Only release-please combines Conventional Commits, a Python and a Node app in one repo, and a release flow that goes through a pull request.

## Decision

We will version the API and the frontend **independently, with SemVer**, and let **release-please** compute every bump from Conventional Commits in a GitHub Actions workflow. Nobody edits a version or a changelog by hand.

**Components and tags**

- Manifest mode with two packages: `services/api` (type `python`, component `api`) and `frontend` (type `node`, component `frontend`). Tags are `api-vX.Y.Z` and `frontend-vX.Y.Z`. Each app has its own `CHANGELOG.md` in its folder.
- The `frontend` package is added to the manifest and the config in the same pull request that creates `frontend/package.json`; until then only `services/api` is configured, because release-please fails when a package's version file doesn't exist.
- The API package also updates its own entry in `services/api/uv.lock` through `extra-files`, so `uv sync --locked` keeps passing.

**From commits to versions**

- `fix` → patch, `feat` → minor, `!` or a `BREAKING CHANGE:` footer → major. `deps` also releases a patch. `chore`, `ci`, `docs`, `test`, `refactor`, `build`, and `style` never release.
- A commit belongs to an app by the paths it touches (`services/api/**` or `frontend/**`), not by its scope. A commit that touches both apps releases both. A commit that touches neither (`docs/`, `.github/`, `infra/`, root files) releases nothing.
- Commit conventions that keep this accurate:
  - The scope names the layer the commit touches (`api`, `frontend`, `infra`, `ci`, `docs`).
  - When a change spans both apps, it is split into one commit per app where possible.
  - Rebase and merge keeps every commit of a pull request, and each one that touches an app lands in its changelog. In pull requests that touch an app, a fix to an earlier commit in the same pull request is squashed into that commit before merging (`git commit --fixup` + `git rebase --autosquash`), so the changelog never lists bugs that never reached `main`. This doesn't apply to ADR or guardrail pull requests: their review commits are kept so the reviewer can see what changed, and their commits never reach a changelog.
- CI checks that every commit in a pull request follows the Conventional Commits format, because release-please silently ignores a commit with a malformed type.

**What "major" means**

- **API:** an incompatible change to the HTTP contract, meaning something an existing client relies on no longer works. That covers removing or renaming an endpoint or a field, adding a required parameter or field, changing a type, a status code, or a behavior, and changing authentication. Database migrations and refactors that leave the contract unchanged are not breaking. A major version of the app does not by itself mean a new URL prefix: how the API evolves beyond `/api/v1` is a separate decision.
- **Frontend:** a change that makes users relearn a main flow, breaks saved URLs or deep links, drops support for a browser, or requires a new major version of the API.

**Before 1.0.0**

- While an app is on `0.x`, a breaking change bumps the minor version (`bump-minor-pre-major`), and a `feat` also bumps the minor version.
- Each app moves to `1.0.0` when it is first deployed to production with real users, by adding a `Release-As: 1.0.0` footer to a commit that touches that app's folder (release-please assigns the footer to a package by path, like any other commit, so an empty commit is ignored), or with `release-as` in that package's config for that one release, removed afterwards. That is the only allowed override of the computed version, and it still goes through the release pull request.

**Release flow**

- One release pull request per app (`separate-pull-requests: true`). It updates itself with every merge to `main`.
- Either engineer merges it, with rebase and merge, when they want to publish that app. It only touches changelogs and version files, none of them guardrail paths, so it follows the rules for code pull requests in ADR 0002. Merging it creates the tag and the GitHub Release, and the tag is what deployment will build from.
- release-please runs with a token from a private GitHub App installed only on this repo, with `contents`, `pull-requests`, and `issues` write permissions, obtained in the workflow with `actions/create-github-app-token`. That way the release pull request runs CI, and the credential is neither tied to either engineer nor expiring. Every action is pinned by SHA, like the rest of CI.

## Consequences

- Versions and changelogs follow the commits with no manual steps, and each app can be released without waiting for the other.
- Releasing is a deliberate act (merging a pull request), and the release pull request always shows what the next release contains.
- Nothing pushes to `main` from CI, so this keeps working unchanged when branch protection is added.
- Commit messages now drive releases: a wrong type means a wrong version or a missing changelog entry. The commit lint catches format errors but not a `fix` that should have been a `feat`. The only fix after the merge is a follow-up commit.
- Rebase and merge, which release-please does not recommend, makes the changelog only as clean as each pull request's commits. Squashing fixups before merging pull requests that touch an app is a new step for both engineers and their agents.
- Routing by path means a scope that does not match the paths is not caught. A `feat(api)` that only touches `frontend/` releases the frontend.
- The frontend's major version is a judgment call that we expect to happen rarely.
- New setup and maintenance: a GitHub App and its private key as a repository secret, the "Allow GitHub Actions to create and approve pull requests" setting, two release-please config files, and the `uv.lock` entry in `extra-files`, whose JSONPath must be verified when it is implemented.
- `release-please-action` v5 is a major version the action's own README does not document yet; the implementation pull request pins it by SHA after checking its release notes.
- Pending:
  - Implementing the release workflow and the commit lint in CI (the lint tool is chosen and justified in that pull request).
  - Bootstrapping release-please: the initial manifest (`services/api: 0.1.0`) and a `bootstrap-sha`, so the first changelog doesn't include every commit since the repo was created.
  - Deploying from tags, which follows the deployment ADRs, including how container images are tagged (release version and commit SHA) so every deployment can be traced back to a commit.
  - Confirming against the release-please docs, when implementing, that `Release-As:` is routed by path in manifest mode.
  - The policy for API versions beyond `/api/v1`.
