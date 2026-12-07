resource "google_service_account" "api" {
  project      = var.project_id
  account_id   = "${local.name_prefix}-api"
  display_name = "Cat Shelter API Runtime (${var.environment})"
  description  = "Least-privilege runtime identity for the FastAPI Cloud Run service and Alembic migration job."

  depends_on = [google_project_service.platform]
}

resource "google_service_account" "frontend" {
  project      = var.project_id
  account_id   = "${local.name_prefix}-fe"
  display_name = "Cat Shelter Frontend Runtime (${var.environment})"
  description  = "Unprivileged runtime identity for the static Nginx frontend Cloud Run service."

  depends_on = [google_project_service.platform]
}

resource "google_project_iam_member" "api_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.api.email}"
}
