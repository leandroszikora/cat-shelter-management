output "tfstate_bucket_name" {
  description = "Name of the GCS bucket storing remote Terraform state."
  value       = google_storage_bucket.tfstate.name
}

output "workload_identity_provider" {
  description = "Full resource name of the Workload Identity Provider (set as GCP_WORKLOAD_IDENTITY_PROVIDER in GitHub)."
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "deployer_service_account_email" {
  description = "Email of the GitHub Actions deployer service account (set as GCP_SERVICE_ACCOUNT in GitHub)."
  value       = google_service_account.github_actions.email
}
