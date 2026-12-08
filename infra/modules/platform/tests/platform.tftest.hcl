mock_provider "google" {}

variables {
  project_id          = "cat-shelter-staging"
  environment         = "staging"
  region              = "europe-west1"
  deletion_protection = false
}

run "provisions_private_postgres16_and_same_origin_cloud_run_services" {
  command = plan

  assert {
    condition     = google_sql_database_instance.postgres.database_version == "POSTGRES_16"
    error_message = "Cloud SQL must use POSTGRES_16."
  }

  assert {
    condition     = google_sql_database_instance.postgres.settings[0].ip_configuration[0].ipv4_enabled == false
    error_message = "Cloud SQL must never expose a public IPv4 address."
  }

  assert {
    condition     = google_sql_database_instance.postgres.settings[0].ip_configuration[0].ssl_mode == "ENCRYPTED_ONLY"
    error_message = "Cloud SQL must enforce SSL/TLS connections."
  }

  assert {
    condition     = google_cloud_run_v2_service.api.template[0].scaling[0].min_instance_count == 0
    error_message = "API service should scale to zero by default."
  }

  assert {
    condition     = google_cloud_run_v2_service.api.template[0].vpc_access[0].egress == "PRIVATE_RANGES_ONLY"
    error_message = "API service must route private ranges over Direct VPC Egress to reach Cloud SQL."
  }

  assert {
    condition     = google_cloud_run_v2_service.api.template[0].containers[0].startup_probe[0].http_get[0].path == "/api/v1/health"
    error_message = "API startup probe must target /api/v1/health."
  }

  assert {
    condition     = contains([for e in google_cloud_run_v2_service.frontend.template[0].containers[0].env : e.name], "API_UPSTREAM_URL")
    error_message = "Frontend Nginx container must receive API_UPSTREAM_URL to reverse-proxy /api/* same-origin."
  }

  assert {
    condition     = google_cloud_run_v2_job.migrations.template[0].template[0].containers[0].args == tolist(["run", "alembic", "upgrade", "head"])
    error_message = "Migrations Cloud Run Job must execute 'uv run alembic upgrade head'."
  }

  assert {
    condition     = google_artifact_registry_repository.containers.format == "DOCKER"
    error_message = "Artifact Registry repository must use DOCKER format."
  }

  assert {
    condition     = length(google_cloud_run_v2_service_iam_member.public_api) == 1 && length(google_cloud_run_v2_service_iam_member.public_frontend) == 1
    error_message = "Public invoker IAM bindings should be created when allow_unauthenticated is true."
  }
}

run "disables_public_invoker_when_allow_unauthenticated_is_false" {
  command = plan

  variables {
    allow_unauthenticated = false
  }

  assert {
    condition     = length(google_cloud_run_v2_service_iam_member.public_api) == 0 && length(google_cloud_run_v2_service_iam_member.public_frontend) == 0
    error_message = "Public invoker IAM bindings must be omitted when allow_unauthenticated is false."
  }
}

run "rejects_unknown_environment_name" {
  command = plan

  variables {
    environment = "qa"
  }

  expect_failures = [
    var.environment,
  ]
}

run "rejects_invalid_subnet_cidr" {
  command = plan

  variables {
    subnet_cidr = "not-a-cidr"
  }

  expect_failures = [
    var.subnet_cidr,
  ]
}
