locals {
  resource_prefix    = "${var.project_name}-${var.environment}"
  secret_path_prefix = "/${var.project_name}/${var.environment}"
}

module "networking" {
  source = "../networking"

  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  azs                  = var.azs
  project_name         = local.resource_prefix
}

module "compute" {
  source = "../compute"

  project     = var.project_name
  environment = var.environment

  project_name       = local.resource_prefix
  private_subnet_ids = module.networking.private_subnet_ids
  vpc_id             = module.networking.vpc_id
  vpc_cidr           = var.vpc_cidr
}

module "security_identity" {
  source = "../security_identity"

  secret_path_prefix = local.secret_path_prefix

  project_name          = local.resource_prefix
  vpc_id                = module.networking.vpc_id
  vpc_cidr              = var.vpc_cidr
  private_subnet_ids    = module.networking.private_subnet_ids
  billing_db_password   = var.billing_db_password
  inventory_db_password = var.inventory_db_password
  rabbitmq_password     = var.rabbitmq_password
}

module "services" {
  source = "../services"

  project_name       = local.resource_prefix
  aws_region         = var.region
  vpc_id             = module.networking.vpc_id
  vpc_cidr           = var.vpc_cidr
  private_subnet_ids = module.networking.private_subnet_ids
  ecs_cluster_id     = module.compute.ecs_cluster_arn
  api_gateway_image  = var.api_gateway_image
  inventory_image    = var.inventory_image
  billing_image      = var.billing_image
  dns_namespace_name = "${local.resource_prefix}.local"

  cognito_user_pool_id   = module.security_identity.user_pool_id
  cognito_client_id      = module.security_identity.user_pool_client_id
  cognito_issuer_url     = module.security_identity.cognito_issuer_url
  ecs_execution_role_arn = module.security_identity.ecs_execution_role_arn

  alb_target_group_arn        = module.security_identity.alb_target_group_arn
  alb_listener_arn            = module.security_identity.alb_listener_arn
  alb_arn_suffix              = module.security_identity.alb_arn_suffix
  alb_target_group_arn_suffix = module.security_identity.target_group_arn_suffix
  alb_security_group_id       = module.security_identity.alb_security_group_id
  ecs_cluster_name            = module.compute.ecs_cluster_name

  billing_db_password_arn   = module.security_identity.ssm_billing_db_password_arn
  inventory_db_password_arn = module.security_identity.ssm_inventory_db_password_arn
  rabbitmq_password_arn     = module.security_identity.ssm_rabbitmq_password_arn
}

