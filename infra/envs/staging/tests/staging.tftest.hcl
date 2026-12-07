mock_provider "google" {}

variables {
  project_id = "cat-shelter-staging"
}

run "staging_uses_cost_optimized_ephemeral_defaults" {
  command = plan

  assert {
    condition     = module.platform.artifact_registry_repository_url == "europe-west1-docker.pkg.dev/cat-shelter-staging/cat-shelter-staging-containers"
    error_message = "Staging Artifact Registry URL must target europe-west1 and staging repository."
  }

  assert {
    condition     = module.platform.migrations_job_name == "cat-shelter-staging-migrations"
    error_message = "Staging migrations job name must be 'cat-shelter-staging-migrations'."
  }
}
