variable "project_id" {
  description = "Target Google Cloud project ID for this environment."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 lowercase letters, digits, or hyphens)."
  }
}

variable "environment" {
  description = "Deployment environment identifier ('staging' or 'prod')."
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be either 'staging' or 'prod'."
  }
}

variable "region" {
  description = "Primary Google Cloud region for Cloud Run, Cloud SQL, and Artifact Registry."
  type        = string
  default     = "europe-west1"
}

variable "app_name" {
  description = "Application slug used as a prefix in GCP resource names."
  type        = string
  default     = "cat-shelter"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,15}$", var.app_name))
    error_message = "app_name must be 3-16 characters, start with a lowercase letter, and contain only lowercase letters, digits, or hyphens."
  }
}

variable "subnet_cidr" {
  description = "RFC 1918 CIDR range for the regional application subnet used by Direct VPC Egress."
  type        = string
  default     = "10.10.0.0/24"

  validation {
    condition     = can(cidrhost(var.subnet_cidr, 0))
    error_message = "subnet_cidr must be a valid IPv4 CIDR block."
  }
}

variable "api_image" {
  description = "Container image URI for the FastAPI backend Cloud Run service and migration job."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "frontend_image" {
  description = "Container image URI for the static Nginx frontend Cloud Run service."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "shelter_timezone" {
  description = "IANA time zone configured for the shelter (passed as TIMEZONE to the API)."
  type        = string
  default     = "Europe/Madrid"
}

variable "extra_cors_origins" {
  description = "Additional allowed CORS origins beyond the frontend Cloud Run URL."
  type        = list(string)
  default     = []
}

variable "api_min_instances" {
  description = "Minimum number of Cloud Run instances for the API service (0 scales to zero)."
  type        = number
  default     = 0

  validation {
    condition     = var.api_min_instances >= 0 && var.api_min_instances <= 20
    error_message = "api_min_instances must be between 0 and 20."
  }
}

variable "api_max_instances" {
  description = "Maximum number of Cloud Run instances for the API service."
  type        = number
  default     = 3

  validation {
    condition     = var.api_max_instances >= 1 && var.api_max_instances <= 100
    error_message = "api_max_instances must be between 1 and 100."
  }
}

variable "frontend_min_instances" {
  description = "Minimum number of Cloud Run instances for the frontend service (0 scales to zero)."
  type        = number
  default     = 0

  validation {
    condition     = var.frontend_min_instances >= 0 && var.frontend_min_instances <= 20
    error_message = "frontend_min_instances must be between 0 and 20."
  }
}

variable "frontend_max_instances" {
  description = "Maximum number of Cloud Run instances for the frontend service."
  type        = number
  default     = 3

  validation {
    condition     = var.frontend_max_instances >= 1 && var.frontend_max_instances <= 100
    error_message = "frontend_max_instances must be between 1 and 100."
  }
}

variable "allow_unauthenticated" {
  description = "Grant public HTTP invocation (roles/run.invoker for allUsers) on the API and frontend Cloud Run services."
  type        = bool
  default     = true
}

variable "db_tier" {
  description = "Cloud SQL machine tier for PostgreSQL 16 (e.g. 'db-f1-micro' or 'db-custom-1-3840')."
  type        = string
  default     = "db-f1-micro"
}

variable "db_availability_type" {
  description = "Cloud SQL high-availability mode: 'ZONAL' (single zone) or 'REGIONAL' (automatic failover)."
  type        = string
  default     = "ZONAL"

  validation {
    condition     = contains(["ZONAL", "REGIONAL"], var.db_availability_type)
    error_message = "db_availability_type must be 'ZONAL' or 'REGIONAL'."
  }
}

variable "db_disk_size_gb" {
  description = "Initial SSD storage size in GB for Cloud SQL PostgreSQL 16 (autoresize is enabled)."
  type        = number
  default     = 10

  validation {
    condition     = var.db_disk_size_gb >= 10
    error_message = "db_disk_size_gb must be at least 10 GB."
  }
}

variable "db_name" {
  description = "Application PostgreSQL database name."
  type        = string
  default     = "cat_shelter"
}

variable "db_user" {
  description = "Application PostgreSQL user name."
  type        = string
  default     = "cat_shelter_app"
}

variable "db_pitr_enabled" {
  description = "Enable Point-in-Time Recovery (WAL archiving) on Cloud SQL."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Protect stateful resources (Cloud SQL instance) against accidental Terraform deletion."
  type        = bool
  default     = true
}
