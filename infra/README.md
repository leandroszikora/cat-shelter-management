# Google Cloud Infrastructure (Terraform)

Declarative Google Cloud infrastructure for Cat Shelter Management, defined with Terraform (`>= 1.7`) and validated with `tflint` and `terraform test`.

## Directory layout

```text
infra/
├── .tflint.hcl             # TFLint configuration (recommended Terraform + Google rulesets)
├── scripts/
│   └── check.sh            # Runs fmt, tflint, validate, and terraform test offline
├── bootstrap/              # One-time setup: GCS remote state bucket + GitHub Actions OIDC (WIF)
│   └── tests/
├── modules/
│   └── platform/           # Reusable stack: VPC, Cloud SQL PG16, Secret Manager, Artifact Registry, Cloud Run
│       └── tests/
└── envs/
    ├── staging/            # Staging root module (cost-optimized, deletion_protection = false)
    │   └── tests/
    └── prod/               # Production root module (PITR + deletion_protection = true)
        └── tests/
```

## Architecture provisioned per environment

- **Networking:** Custom-mode VPC, regional subnet (`europe-west1` by default) with Private Google Access, and Private Service Access peering so Cloud SQL has **no public IPv4 address**.
- **Database:** Cloud SQL for PostgreSQL 16 (`POSTGRES_16`) on private IP only, SSL enforced (`ENCRYPTED_ONLY`), automated daily backups, and Point-in-Time Recovery + deletion protection enabled in `prod`.
- **Secrets & IAM:** Secret Manager secrets for the DB password, SQLAlchemy `DATABASE_URL` (`postgresql+psycopg://...`), and JWT `SECRET_KEY`, with secret-level `roles/secretmanager.secretAccessor` granted strictly to the API runtime service account.
- **Containers:** Artifact Registry Docker repository with automatic cleanup policies (prunes untagged images older than 14 days, keeps recent tagged releases).
- **Compute:**
  - `api` **Cloud Run v2 service** (FastAPI, Direct VPC Egress to private ranges, `/api/v1/health` startup & liveness probes, scale-to-zero by default).
  - `migrations` **Cloud Run v2 job** (`uv run alembic upgrade head`) sharing the API VPC access and secrets so schema migrations run once per deployment before traffic shifts.
  - `frontend` **Cloud Run v2 service** (unprivileged Nginx static SPA container on port `8080`, isolated service account with zero GCP permissions, scale-to-zero).

## Local checks (no GCP account required)

All formatting, static analysis, schema validation, and mocked-provider unit/integration tests run offline:

```bash
bash infra/scripts/check.sh
```

Or step by step:

```bash
terraform -chdir=infra fmt -check -recursive
tflint --init --config=infra/.tflint.hcl
terraform -chdir=infra/modules/platform init -backend=false && terraform -chdir=infra/modules/platform test
terraform -chdir=infra/envs/staging init -backend=false && terraform -chdir=infra/envs/staging test
terraform -chdir=infra/envs/prod init -backend=false && terraform -chdir=infra/envs/prod test
```

## Connecting the Google Cloud account (remote state + CI/CD)

Once the Google Cloud project(s) exist, transition from local development to remote state and automated GitHub Actions deployments in four steps:

1. **Authenticate locally and apply `infra/bootstrap`:**
   ```bash
   gcloud auth application-default login
   cp infra/bootstrap/terraform.tfvars.example infra/bootstrap/terraform.tfvars
   # Edit infra/bootstrap/terraform.tfvars with your real GCP project IDs
   terraform -chdir=infra/bootstrap init
   terraform -chdir=infra/bootstrap apply
   ```
   Record the three outputs: `tfstate_bucket_name`, `workload_identity_provider`, and `deployer_service_account_email`.

2. **Switch `staging` and `prod` to the remote GCS backend:**
   In `infra/envs/staging/backend.tf` and `infra/envs/prod/backend.tf`, replace `backend "local" {}` with the `backend "gcs"` block and migrate state:
   ```bash
   terraform -chdir=infra/envs/staging init -migrate-state -backend-config="bucket=<tfstate_bucket_name>"
   terraform -chdir=infra/envs/prod init -migrate-state -backend-config="bucket=<tfstate_bucket_name>"
   ```

3. **Configure GitHub repository variables (Settings → Secrets and variables → Actions → Variables):**
   - `TF_STATE_BUCKET`: `<tfstate_bucket_name>`
   - `GCP_WORKLOAD_IDENTITY_PROVIDER`: `<workload_identity_provider>`
   - `GCP_SERVICE_ACCOUNT`: `<deployer_service_account_email>`
   - `GCP_PROJECT_ID_STAGING`: staging GCP project ID
   - `GCP_PROJECT_ID_PROD`: production GCP project ID

4. **Configure GitHub Environments (`staging` and `prod`):**
   Add required reviewers on the `prod` GitHub Environment so `.github/workflows/infra.yml` automatically applies `staging` on merge to `main` and pauses for approval before applying `prod`.
