output "artifact_registry_repository_url" {
  description = "Docker repository base URL in Artifact Registry for pushing API and frontend images."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.containers.repository_id}"
}

output "api_url" {
  description = "HTTPS URL of the FastAPI Cloud Run service."
  value       = google_cloud_run_v2_service.api.uri
}

output "frontend_url" {
  description = "HTTPS URL of the frontend Cloud Run service."
  value       = google_cloud_run_v2_service.frontend.uri
}

output "migrations_job_name" {
  description = "Cloud Run Job name used to run 'alembic upgrade head' during CI/CD deployments."
  value       = google_cloud_run_v2_job.migrations.name
}

output "cloud_sql_instance_connection_name" {
  description = "Cloud SQL PostgreSQL 16 connection name (<project>:<region>:<instance>)."
  value       = google_sql_database_instance.postgres.connection_name
}

output "cloud_sql_private_ip" {
  description = "Private VPC IPv4 address of the Cloud SQL PostgreSQL 16 instance."
  value       = google_sql_database_instance.postgres.private_ip_address
}

output "api_service_account_email" {
  description = "Email of the runtime service account attached to the API Cloud Run service."
  value       = google_service_account.api.email
}

output "frontend_service_account_email" {
  description = "Email of the runtime service account attached to the frontend Cloud Run service."
  value       = google_service_account.frontend.email
}
