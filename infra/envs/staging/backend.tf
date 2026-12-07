# Local backend is active until the Google Cloud account and bootstrap bucket exist.
# Once `infra/bootstrap` has created the GCS state bucket, replace `backend "local" {}`
# with the `backend "gcs"` block below and run:
#   terraform init -migrate-state -backend-config="bucket=<TFSTATE_BUCKET>"
terraform {
  backend "local" {}

  # backend "gcs" {
  #   prefix = "envs/staging"
  # }
}
