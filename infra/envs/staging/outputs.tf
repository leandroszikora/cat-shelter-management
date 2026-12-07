output "artifact_registry_repository_url" {
  description = "Staging Docker repository URL in Artifact Registry."
  value       = module.platform.artifact_registry_repository_url
}

output "api_url" {
  description = "Staging FastAPI Cloud Run HTTPS URL."
  value       = module.platform.api_url
}

output "frontend_url" {
  description = "Staging frontend Cloud Run HTTPS URL."
  value       = module.platform.frontend_url
}

output "migrations_job_name" {
  description = "Staging Cloud Run Job name for Alembic database migrations."
  value       = module.platform.migrations_job_name
}

output "cloud_sql_instance_connection_name" {
  description = "Staging Cloud SQL PostgreSQL 16 connection name."
  value       = module.platform.cloud_sql_instance_connection_name
}
