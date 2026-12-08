# 0004. Provision GCP infrastructure with Terraform

Date: 2026-12-07

## Status

Proposed

## Context

- Two engineers and their coding agents build and operate the application together across three environments: `local` (run via Docker Compose for day-to-day development and verification), `staging` on Google Cloud, and `prod` on Google Cloud (`AGENTS.md`, `docs/roadmap.md`).
- The target Google Cloud project has not been created yet, so cloud infrastructure definitions must be authored, linted, validated, and unit-tested locally and in CI before live cloud credentials exist.
- For version `v0`, the application will only be deployed to `staging` (alongside `local` on Docker Compose); `prod` will not be provisioned until after `v0`, though both cloud environments (`staging` and `prod`) should share the same structure so configuration drift does not cause surprises when `prod` goes live.
- Provisioning and deployments will run from GitHub Actions. Storing long-lived Google Cloud service account JSON keys in GitHub secrets creates a credential-rotation burden and a leak risk.

Options considered:

1. **Provision resources manually in the Google Cloud Console or with Imperative `gcloud` scripts.** Fast for a single spike, but impossible to lint or test offline, prone to drift between `staging` and `prod`, and hard for the other engineer or an agent to review in pull requests.
2. **Pulumi (Python or TypeScript).** Uses languages already in our stack, but requires a Pulumi backend/state account or custom state setup, adds runtime dependencies, and has fewer off-the-shelf static linters than HCL.
3. **OpenTofu.** Drop-in HCL alternative under MPL-2.0, compatible with the `hashicorp/google` provider, and viable if licensing becomes an issue for us; however, our team and standard GCP documentation already standardize on the HashiCorp Terraform CLI.
4. **Terraform with reusable modules under `infra/`, remote state in Cloud Storage (GCS), and GitHub Actions authenticated via Workload Identity Federation (OIDC).** Industry-standard declarative HCL for GCP (`hashicorp/google` provider), supports offline `terraform fmt`, `terraform validate`, `terraform test` (mock providers), and `tflint`, and avoids static JSON keys via keyless OIDC federation.

## Decision

We will define and manage all Google Cloud infrastructure as code with Terraform (`>= 1.7`) under `infra/`, structured into reusable modules (`infra/modules/`) and per-environment roots (`infra/envs/staging`, `infra/envs/prod`), while keeping `local` as our Docker Compose environment outside Terraform.

- During `v0`, only `staging` will be deployed on Google Cloud (in addition to `local` via Docker Compose); `infra/envs/prod` is defined and validated in the repository from the start so it stays in lockstep with `staging`, and will be provisioned once the project is ready for production release.
- Until the Google Cloud account is provisioned, cloud environment roots use a local backend (gitignored) so formatting, `tflint`, `terraform validate`, and `terraform test` with mocked providers run locally and in GitHub Actions without cloud credentials.
- Once the Google Cloud project exists, a small `infra/bootstrap/` configuration creates the versioned GCS state bucket and GitHub Actions Workload Identity Federation (OIDC) pool/provider, and both environment roots store remote `.tfstate` in GCS with object versioning and native state locking.
- Every pull request touching `infra/` runs `terraform fmt -check`, `tflint`, `terraform validate`, `terraform test`, and (once GCP is connected) `terraform plan`; `terraform apply` runs from CI/CD after merge to `main` using short-lived OIDC tokens instead of static service account keys.

## Consequences

- Cloud infrastructure changes go through the same pull-request review and automated checks (`terraform fmt`, `tflint`, `terraform validate`, `terraform test`) as application code. Both `staging` and `prod` instantiate the same modules, even while only `staging` is deployed during `v0` (avoiding fixed cloud costs in `prod` until needed), and `local` stays lightweight on Docker Compose without requiring Terraform or GCP credentials for daily work.
- Keyless authentication with Workload Identity Federation eliminates static `service-account*.json` secrets in GitHub Actions.
- Chicken-and-egg bootstrap step: the GCS state bucket and initial project APIs/WIF pool must be bootstrapped once by an administrator with local `gcloud auth application-default login` before CI can take over remote state and automated applies.
- State sensitivity: Terraform state files can contain sensitive metadata (such as connection metadata or generated passwords if any are managed in Terraform), so GCS state buckets must enforce uniform bucket-level access, public-access prevention, versioning, and least-privilege IAM.
- Terraform (`>= 1.6`) is licensed under the Business Source License (BSL 1.1). For internal infrastructure management of our cat shelter application this imposes no restriction (as of December 2026); if licensing ever becomes a concern, our HCL layout remains compatible with OpenTofu.
- Which specific Google Cloud runtime services we provision (`Cloud Run`, `Cloud SQL`, `Secret Manager`, `Artifact Registry`) is recorded separately in ADR 0005.
