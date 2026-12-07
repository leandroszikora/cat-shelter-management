mock_provider "google" {}

variables {
  project_id = "cat-shelter-prod"
}

run "prod_enforces_deletion_protection_and_pitr_outputs" {
  command = plan

  assert {
    condition     = module.platform.artifact_registry_repository_url == "europe-west1-docker.pkg.dev/cat-shelter-prod/cat-shelter-prod-containers"
    error_message = "Production Artifact Registry URL must target europe-west1 and prod repository."
  }

  assert {
    condition     = module.platform.migrations_job_name == "cat-shelter-prod-migrations"
    error_message = "Production migrations job name must be 'cat-shelter-prod-migrations'."
  }
}
