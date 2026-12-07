module "platform" {
  source = "../../modules/platform"

  project_id             = var.project_id
  environment            = "prod"
  region                 = var.region
  subnet_cidr            = "10.20.0.0/24"
  api_image              = var.api_image
  frontend_image         = var.frontend_image
  shelter_timezone       = var.shelter_timezone
  extra_cors_origins     = var.extra_cors_origins
  api_min_instances      = var.api_min_instances
  api_max_instances      = 5
  frontend_min_instances = 0
  frontend_max_instances = 5
  db_tier                = var.db_tier
  db_availability_type   = var.db_availability_type
  db_disk_size_gb        = 20
  db_pitr_enabled        = true
  deletion_protection    = true
}
