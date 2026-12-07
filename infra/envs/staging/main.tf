module "platform" {
  source = "../../modules/platform"

  project_id             = var.project_id
  environment            = "staging"
  region                 = var.region
  subnet_cidr            = "10.10.0.0/24"
  api_image              = var.api_image
  frontend_image         = var.frontend_image
  shelter_timezone       = var.shelter_timezone
  extra_cors_origins     = var.extra_cors_origins
  api_min_instances      = 0
  api_max_instances      = 2
  frontend_min_instances = 0
  frontend_max_instances = 2
  db_tier                = "db-f1-micro"
  db_availability_type   = "ZONAL"
  db_disk_size_gb        = 10
  db_pitr_enabled        = false
  deletion_protection    = false
}
