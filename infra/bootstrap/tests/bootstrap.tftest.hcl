mock_provider "google" {}

variables {
  project_id         = "cat-shelter-admin"
  region             = "europe-west1"
  github_repository  = "leandroszikora/cat-shelter-management"
  target_project_ids = ["cat-shelter-staging", "cat-shelter-prod"]
}

run "creates_hardened_tfstate_bucket_and_oidc_pool" {
  command = plan

  assert {
    condition     = google_storage_bucket.tfstate.name == "cat-shelter-admin-tfstate"
    error_message = "Default state bucket name must follow '<project_id>-tfstate'."
  }

  assert {
    condition     = google_storage_bucket.tfstate.public_access_prevention == "enforced"
    error_message = "State bucket must enforce public access prevention."
  }

  assert {
    condition     = google_storage_bucket.tfstate.uniform_bucket_level_access == true
    error_message = "State bucket must enable uniform bucket-level access."
  }

  assert {
    condition     = google_storage_bucket.tfstate.versioning[0].enabled == true
    error_message = "State bucket must enable object versioning."
  }

  assert {
    condition     = google_storage_bucket.tfstate.force_destroy == false
    error_message = "State bucket must not allow force_destroy by default."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.github.oidc[0].issuer_uri == "https://token.actions.githubusercontent.com"
    error_message = "OIDC provider must trust GitHub Actions issuer URI."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.github.attribute_condition == "assertion.repository == \"leandroszikora/cat-shelter-management\""
    error_message = "OIDC attribute_condition must restrict tokens to the configured GitHub repository."
  }
}

run "rejects_invalid_github_repository_format" {
  command = plan

  variables {
    github_repository = "not-a-valid-repo-slug"
  }

  expect_failures = [
    var.github_repository,
  ]
}

run "rejects_invalid_gcp_project_id" {
  command = plan

  variables {
    project_id = "INVALID_PROJECT!"
  }

  expect_failures = [
    var.project_id,
  ]
}
