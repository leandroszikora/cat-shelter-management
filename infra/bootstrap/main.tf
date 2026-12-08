locals {
  state_bucket_name = coalesce(var.state_bucket_name, "${var.project_id}-tfstate")
  managed_projects  = toset(distinct(concat([var.project_id], var.target_project_ids)))

  bootstrap_apis = toset([
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ])

  planner_project_roles = toset([
    "roles/iam.securityReviewer",
    "roles/secretmanager.viewer",
    "roles/viewer",
  ])

  applier_project_roles = toset([
    "roles/artifactregistry.admin",
    "roles/cloudsql.admin",
    "roles/compute.networkAdmin",
    "roles/iam.serviceAccountAdmin",
    "roles/iam.serviceAccountUser",
    "roles/resourcemanager.projectIamAdmin",
    "roles/run.admin",
    "roles/secretmanager.admin",
    "roles/servicenetworking.networksAdmin",
    "roles/serviceusage.serviceUsageAdmin",
  ])

  planner_role_pairs = flatten([
    for project in local.managed_projects : [
      for role in local.planner_project_roles : {
        key     = "${project}:${role}"
        project = project
        role    = role
      }
    ]
  ])

  applier_role_pairs = flatten([
    for project in local.managed_projects : [
      for role in local.applier_project_roles : {
        key     = "${project}:${role}"
        project = project
        role    = role
      }
    ]
  ])
}

resource "google_project_service" "bootstrap" {
  for_each = local.bootstrap_apis

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "tfstate" {
  name                        = local.state_bucket_name
  project                     = var.project_id
  location                    = var.region
  force_destroy               = var.force_destroy_state_bucket
  public_access_prevention    = "enforced"
  uniform_bucket_level_access = true

  versioning {
    enabled = true
  }

  lifecycle_rule {
    action {
      type = "Delete"
    }
    condition {
      num_newer_versions = 10
      with_state         = "ARCHIVED"
    }
  }

  labels = {
    app        = "cat-shelter"
    managed_by = "terraform"
    purpose    = "tfstate"
  }

  depends_on = [google_project_service.bootstrap]
}

resource "google_service_account" "github_actions_planner" {
  project      = var.project_id
  account_id   = "github-actions-planner"
  display_name = "GitHub Actions Terraform Planner (Read-Only)"
  description  = "Read-only CI identity used by pull requests to run terraform plan via Workload Identity Federation."

  depends_on = [google_project_service.bootstrap]
}

resource "google_service_account" "github_actions_applier" {
  project      = var.project_id
  account_id   = "github-actions-applier"
  display_name = "GitHub Actions Terraform Applier (main only)"
  description  = "Deployer CI identity restricted via OIDC attribute.ref to refs/heads/main."

  depends_on = [google_project_service.bootstrap]
}

resource "google_storage_bucket_iam_member" "planner_state_viewer" {
  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.github_actions_planner.email}"
}

resource "google_storage_bucket_iam_member" "applier_state_admin" {
  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.github_actions_applier.email}"
}

resource "google_project_iam_member" "planner_roles" {
  for_each = { for pair in local.planner_role_pairs : pair.key => pair }

  project = each.value.project
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.github_actions_planner.email}"
}

resource "google_project_iam_member" "applier_roles" {
  for_each = { for pair in local.applier_role_pairs : pair.key => pair }

  project = each.value.project
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.github_actions_applier.email}"
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = "github-actions-pool"
  display_name              = "GitHub Actions Pool"
  description               = "OIDC identity pool for GitHub Actions workflows."

  depends_on = [google_project_service.bootstrap]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC Provider"
  description                        = "Trusts tokens issued by GitHub Actions exclusively for ${var.github_repository}."

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.ref"        = "assertion.ref"
    "attribute.repository" = "assertion.repository"
  }

  attribute_condition = "assertion.repository == \"${var.github_repository}\""

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account_iam_member" "planner_oidc_binding" {
  service_account_id = google_service_account.github_actions_planner.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repository}"
}

resource "google_service_account_iam_member" "applier_oidc_binding" {
  service_account_id = google_service_account.github_actions_applier.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.ref/refs/heads/main"
}
