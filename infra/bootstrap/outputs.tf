output "tfstate_bucket_name" {
  description = "Name of the GCS bucket storing remote Terraform state."
  value       = google_storage_bucket.tfstate.name
}

output "workload_identity_provider" {
  description = "Full resource name of the Workload Identity Provider (set as GCP_WORKLOAD_IDENTITY_PROVIDER in GitHub)."
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "planner_service_account_email" {
  description = "Email of the read-only GitHub Actions planner service account (set as GCP_PLANNER_SERVICE_ACCOUNT in GitHub)."
  value       = google_service_account.github_actions_planner.email
}

output "applier_service_account_email" {
  description = "Email of the main-restricted GitHub Actions applier service account (set as GCP_APPLIER_SERVICE_ACCOUNT in GitHub)."
  value       = google_service_account.github_actions_applier.email
}
