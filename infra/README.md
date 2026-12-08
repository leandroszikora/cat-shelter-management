# Google Cloud Infrastructure (Terraform)

Declarative Google Cloud infrastructure for Cat Shelter Management, defined with Terraform (`~> 1.17.0` in root modules, `>= 1.7.0` in child modules) and validated offline with `tflint` and `terraform test`.

> The `local` environment runs via Docker Compose outside Terraform (`AGENTS.md`). During `v0`, only `staging` is provisioned and deployed on Google Cloud; `infra/envs/prod` shares the same module so it stays validated and drift-free until production release.

## Directory layout

```text
infra/
├── .tflint.hcl             # TFLint configuration (recommended Terraform + Google rulesets)
├── scripts/
│   └── check.sh            # Runs fmt, tflint, validate, and terraform test offline
├── bootstrap/              # One-time setup: GCS remote state bucket + split GitHub OIDC identities
│   └── tests/
├── modules/
│   └── platform/           # Reusable stack: VPC, Cloud SQL PG16, Secret Manager, Artifact Registry, Cloud Run
│       └── tests/
└── envs/
    ├── staging/            # Staging root module (deployed in v0, cost-optimized, deletion_protection = false)
    │   └── tests/
    └── prod/               # Production root module (provisioned post-v0, PITR + deletion_protection = true)
        └── tests/
```

## Architecture provisioned per environment (ADR 0004 & ADR 0005)

- **Networking:** Custom-mode VPC, regional subnet (`europe-west1` by default) with Private Google Access, and Private Service Access peering so Cloud SQL has **no public IPv4 address**.
- **Database:** Cloud SQL for PostgreSQL 16 (`POSTGRES_16`) on private IP only, SSL enforced (`ENCRYPTED_ONLY`), automated daily backups, and Point-in-Time Recovery + deletion protection enabled in `prod`.
- **Secrets & IAM:** Secret Manager secrets for SQLAlchemy `DATABASE_URL` (`postgresql+psycopg://...`) and JWT `SECRET_KEY` (no duplicate DB-password secret), with secret-level `roles/secretmanager.secretAccessor` granted strictly to the API runtime service account.
- **Containers:** Artifact Registry Docker repository with automatic cleanup policies (prunes untagged images older than 14 days, keeps recent tagged releases).
- **Compute (same-origin cookie topology):**
  - `api` **Cloud Run v2 service** (FastAPI, Direct VPC Egress to private ranges, `/api/v1/health` startup & liveness probes, scale-to-zero by default).
  - `frontend` **Cloud Run v2 service** (unprivileged Nginx container on port `8080` serving the SPA and reverse-proxying `/api/*` to `API_UPSTREAM_URL` so the browser sees one origin from day one on `*.run.app`, `SameSite=Lax` cookies work without a custom domain, and browser CORS is eliminated).
  - `migrations` **Cloud Run v2 job** (`uv run alembic upgrade head`) sharing the API VPC access and secrets, executed before rolling out a new `api` service revision.

## Local checks (no GCP account required)

All formatting, static analysis, schema validation, and mocked-provider unit/integration tests run offline:

```bash
bash infra/scripts/check.sh
```

## Connecting the Google Cloud account (remote state + CI/CD)

Once the Google Cloud project exists, transition from local development to remote state and automated GitHub Actions deployments in four steps:

1. **Authenticate locally and apply `infra/bootstrap`:**
   ```bash
   gcloud auth application-default login
   cp infra/bootstrap/terraform.tfvars.example infra/bootstrap/terraform.tfvars
   # Edit infra/bootstrap/terraform.tfvars with your real GCP project IDs and GitHub owner/repo
   terraform -chdir=infra/bootstrap init
   terraform -chdir=infra/bootstrap apply
   ```
   Record the four outputs: `tfstate_bucket_name`, `workload_identity_provider`, `planner_service_account_email`, and `applier_service_account_email`.

2. **Switch `staging` (and `prod` when provisioned) to the remote GCS backend:**
   In `infra/envs/staging/backend.tf` (and `infra/envs/prod/backend.tf`), replace `backend "local" {}` with the `backend "gcs"` block and migrate state:
   ```bash
   terraform -chdir=infra/envs/staging init -migrate-state -backend-config="bucket=<tfstate_bucket_name>"
   ```

3. **Configure GitHub repository variables (Settings → Secrets and variables → Actions → Variables):**
   - `TF_STATE_BUCKET`: `<tfstate_bucket_name>`
   - `GCP_WORKLOAD_IDENTITY_PROVIDER`: `<workload_identity_provider>`
   - `GCP_PLANNER_SERVICE_ACCOUNT`: `<planner_service_account_email>` (read-only PR plans)
   - `GCP_APPLIER_SERVICE_ACCOUNT`: `<applier_service_account_email>` (`refs/heads/main` applies only)
   - `GCP_PROJECT_ID_STAGING`: staging GCP project ID
   - `GCP_PROJECT_ID_PROD`: leave unset during `v0`; set once `prod` is provisioned

4. **Deployment gates:**
   - Pull requests touching `infra/` require the other engineer's approval (`AGENTS.md` guardrail path) and run `terraform plan -lock=false` via the read-only planner identity.
   - Merging to `main` automatically runs `terraform apply` on `staging`.
   - Applying `prod` (post-`v0`) requires manually triggering `.github/workflows/infra.yml` via `workflow_dispatch` on `main` with `apply_prod = true`.
