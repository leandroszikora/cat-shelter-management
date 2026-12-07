variable "project_id" {
  description = "Google Cloud project ID that hosts the Terraform state bucket and Workload Identity Pool."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 lowercase letters, digits, or hyphens)."
  }
}

variable "region" {
  description = "Default GCP region for the Terraform remote state bucket."
  type        = string
  default     = "europe-west1"
}

variable "state_bucket_name" {
  description = "Globally unique GCS bucket name for Terraform remote state (defaults to <project_id>-tfstate)."
  type        = string
  default     = null
}

variable "github_repository" {
  description = "GitHub repository allowed to authenticate via OIDC, in 'owner/repo' format."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must be in 'owner/repo' format (e.g. 'leandroszikora/cat-shelter-management')."
  }
}

variable "target_project_ids" {
  description = "List of GCP project IDs (e.g. staging and prod, or the single shared project) that the CI deployer service account will manage."
  type        = list(string)
  default     = []
}

variable "force_destroy_state_bucket" {
  description = "Allow destroying the Terraform state bucket even when non-empty. Keep false outside ephemeral tests."
  type        = bool
  default     = false
}
