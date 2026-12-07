variable "project_id" {
  description = "Google Cloud project ID for the staging environment."
  type        = string
}

variable "region" {
  description = "Google Cloud region for staging resources."
  type        = string
  default     = "europe-west1"
}

variable "api_image" {
  description = "Container image URI for the staging FastAPI backend."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "frontend_image" {
  description = "Container image URI for the staging React Nginx frontend."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello:latest"
}

variable "shelter_timezone" {
  description = "IANA time zone configured for the shelter."
  type        = string
  default     = "Europe/Madrid"
}

variable "extra_cors_origins" {
  description = "Optional extra CORS origins allowed on the staging API."
  type        = list(string)
  default     = []
}
