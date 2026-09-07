locals {
  project_name = "code-keeper"
  environment  = "production"
}

module "platform" {
  source = "../../modules/platform"

  project_name          = local.project_name
  environment           = local.environment
  region                = var.region
  vpc_cidr              = var.vpc_cidr
  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  azs                   = var.azs
  api_gateway_image     = var.api_gateway_image
  inventory_image       = var.inventory_image
  billing_image         = var.billing_image
  billing_db_password   = var.billing_db_password
  inventory_db_password = var.inventory_db_password
  rabbitmq_password     = var.rabbitmq_password
}
