# 0004. Provision GCP infrastructure with Terraform

Date: 2026-12-08

## Status

Proposed

## Context

- Two engineers and their coding agents build and operate the application together across three environments: `local` (run via Docker Compose for day-to-day development and verification), `staging` on Google Cloud, and `prod` on Google Cloud (`AGENTS.md`, `docs/roadmap.md`).
- The target Google Cloud project has not been created yet, so cloud infrastructure definitions must be authored, linted, validated, and unit-tested locally and in CI before live cloud credentials exist.
- For version `v0`, the application will only be deployed to `staging` (alongside `local` on Docker Compose); `prod` will not be provisioned until after `v0`, though both cloud environments (`staging` and `prod`) should share the same structure so configuration drift does not cause surprises when `prod` goes live.
- Provisioning and deployments will run from GitHub Actions. Storing long-lived Google Cloud service account JSON keys in GitHub secrets creates a credential-rotation burden and a leak risk.
- Under ADR 0002, ordinary code PRs can be self-merged once CI is green, and GitHub Free for private repositories does not support required reviewers on GitHub Environments; without extra workflow rules, an unreviewed change could auto-apply to production infrastructure.

Options considered:

1. **Provision resources manually in the Google Cloud Console or with imperative `gcloud` scripts.** Fast for a single spike, but impossible to lint or unit-test offline, prone to drift between `staging` and `prod`, and hard for the other engineer or an agent to review in pull requests.
2. **Pulumi (Python or TypeScript).** Uses languages already in our stack and can store state in a GCS bucket (`pulumi login gs://...`) without a Pulumi Cloud account, but introduces language SDK/runtime dependencies for infrastructure definitions and lacks HCL's lightweight static GCP linter ecosystem (`tflint` with `tflint-ruleset-google`).
3. **OpenTofu.** MPL-2.0 fork of Terraform compatible with HCL and the `hashicorp/google` provider. It avoids HashiCorp's Business Source License (BSL 1.1), which would matter if we offered a competing hosted Terraform product; however, upstream `hashicorp/google` provider documentation and official GitHub Actions examples target the Terraform CLI first, and Terraform `>= 1.7`'s native `terraform test` with `mock_provider` is well established. Keeping standard HCL preserves a low-friction switch to OpenTofu if licensing ever becomes a concern.
4. **Terraform with reusable modules under `infra/`, remote state in Cloud Storage (GCS), and GitHub Actions authenticated via Workload Identity Federation (OIDC).** Industry-standard declarative HCL for GCP (`hashicorp/google` provider), supports offline `terraform fmt`, `terraform validate`, `terraform test` (`mock_provider`), and `tflint`, and avoids static JSON keys via keyless OIDC federation.

## Decision

We will define and manage all Google Cloud infrastructure as code with Terraform under `infra/`, structured into reusable modules (`infra/modules/`) and per-environment roots (`infra/envs/staging`, `infra/envs/prod`), while keeping `local` as our Docker Compose environment outside Terraform.

- **Version pinning and lockfiles:** reusable child modules declare `required_version = ">= 1.7.0"`, whereas every root configuration (`infra/bootstrap`, `infra/envs/staging`, `infra/envs/prod`) pins a minor Terraform release (`~> 1.17.0`, matching CI) and commits `.terraform.lock.hcl` with multi-platform provider hashes so local and CI runs execute identical provider binaries.
- **Phased rollout (`v0` in `staging` only):** during `v0`, only `staging` will be deployed on Google Cloud (in addition to `local` via Docker Compose); `infra/envs/prod` is defined and validated in the repository from the start so it stays in lockstep with `staging`, and will be provisioned once the project is ready for production release.
- **Offline validation before GCP exists:** until the Google Cloud account is provisioned, cloud environment roots use a local backend (gitignored) so formatting, `tflint`, `terraform validate`, and `terraform test` with mocked providers run locally and in GitHub Actions without cloud credentials.
- **Remote state and least-privilege Workload Identity Federation:** once the Google Cloud project exists, `infra/bootstrap/` provisions a versioned GCS state bucket (uniform bucket-level access, enforced public-access prevention, native state locking) and a GitHub Actions Workload Identity Pool/Provider whose `attribute_condition` accepts OIDC tokens **only** from this GitHub repository. Bootstrap creates two separate service accounts:
  - a **read-only planner identity** bound to the repository (`attribute.repository`) with viewer permissions and `roles/storage.objectViewer` on the state bucket, used by `terraform plan -lock=false` on pull requests so unmerged branches cannot mutate cloud resources or state; and
  - an **applier identity** restricted further to `attribute.ref == "refs/heads/main"`, used only by `terraform apply` runs on `main`.
- **Guardrail review and `prod` apply gate:** `infra/` is added to the guardrail paths in `AGENTS.md`, requiring the other engineer's approval before merging any PR that touches infrastructure. Every PR touching `infra/` runs `terraform fmt -check`, `tflint`, `terraform validate`, `terraform test`, and (once GCP is connected) `terraform plan`; merging to `main` automatically runs `terraform apply` for `staging` only, whereas `prod` (once provisioned) is applied exclusively via a manual `workflow_dispatch` on `main` triggered by a person.

## Consequences

- Cloud infrastructure changes go through mandatory second-person review (`infra/` guardrail path) and automated checks (`terraform fmt`, `tflint`, `terraform validate`, `terraform test`) before reaching `main`. Both `staging` and `prod` instantiate the same modules while avoiding fixed `prod` cloud costs during `v0`, and `local` stays lightweight on Docker Compose without requiring Terraform or GCP credentials for daily work.
- Separating the read-only PR planner identity from the `main`-only applier identity ensures an unreviewed pull request can preview infrastructure changes without holding write access to GCP or remote `.tfstate`, while eliminating static `service-account*.json` secrets in GitHub.
- Like branch protection in ADR 0001 and ADR 0002, requiring the other engineer's approval on `infra/` PRs and reserving `prod` `workflow_dispatch` runs for agreed releases are team agreements rather than hard GitHub-enforced gates, because GitHub Free for private repositories does not offer required code-owner reviews or required reviewers on GitHub Environments. The WIF `attribute.ref == "refs/heads/main"` condition still enforces in GCP IAM that `apply` cannot run from non-`main` branches.
- Chicken-and-egg bootstrap step: the GCS state bucket and initial project APIs/WIF pool must be bootstrapped once by an administrator with local `gcloud auth application-default login` before CI can take over remote state and automated applies.
- State sensitivity: Terraform state files can contain sensitive values (such as database passwords or connection strings), so GCS state buckets must enforce uniform bucket-level access, public-access prevention, versioning, and least-privilege IAM.
- Terraform (`>= 1.6`) is licensed under the Business Source License (BSL 1.1). For internal infrastructure management of our application this imposes no restriction (as of December 2026); if licensing ever becomes a concern, our HCL layout remains compatible with OpenTofu.
- Which specific Google Cloud runtime services we provision (`Cloud Run`, `Cloud SQL`, `Secret Manager`, `Artifact Registry`) is recorded separately in ADR 0005.
