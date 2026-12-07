variable "project_id" {
  description = "Google Cloud project ID for the production environment."
  type        = string
}

variable "region" {
  description = "Google Cloud region for production resources."
  type        = string
  default     = "europe-west1"
}

variable "api_image" {
  description = "Container image URI for the production FastAPI backend."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "frontend_image" {
  description = "Container image URI for the production React Nginx frontend."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "shelter_timezone" {
  description = "IANA time zone configured for the shelter."
  type        = string
  default     = "Europe/Madrid"
}

variable "extra_cors_origins" {
  description = "Additional allowed CORS origins (e.g. custom production domain https://app.shelter.org)."
  type        = list(string)
  default     = []
}

variable "db_tier" {
  description = "Production Cloud SQL PostgreSQL 16 tier (default db-g1-small; upgradeable to db-custom-1-3840)."
  type        = string
  default     = "db-g1-small"
}

variable "db_availability_type" {
  description = "Cloud SQL HA mode for production ('ZONAL' initially for cost control, 'REGIONAL' for automatic failover)."
  type        = string
  default     = "ZONAL"
}

variable "api_min_instances" {
  description = "Minimum warm API instances in production (0 scales to zero; set to 1 to eliminate cold starts)."
  type        = number
  default     = 0
}
