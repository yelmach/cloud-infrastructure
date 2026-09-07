output "vpc_id" {
  description = "The ID of the provisioned VPC"
  value       = module.platform.vpc_id
}

output "public_subnet_ids" {
  description = "The IDs of the public subnets"
  value       = module.platform.public_subnet_ids
}

output "private_subnet_ids" {
  description = "The IDs of the private subnets"
  value       = module.platform.private_subnet_ids
}

output "dns_namespace_name" {
  description = "The domain name of the Private DNS Namespace for service discovery"
  value       = module.platform.dns_namespace_name
}

output "inventory_db_endpoint" {
  description = "Internal service discovery endpoint for Inventory Database"
  value       = module.platform.inventory_db_endpoint
}

output "billing_db_endpoint" {
  description = "Internal service discovery endpoint for Billing Database"
  value       = module.platform.billing_db_endpoint
}

output "rabbit_queue_endpoint" {
  description = "Internal service discovery endpoint for RabbitMQ"
  value       = module.platform.rabbit_queue_endpoint
}

output "inventory_app_endpoint" {
  description = "Internal service discovery endpoint for Inventory Application service"
  value       = module.platform.inventory_app_endpoint
}

output "api_gateway_endpoint" {
  description = "Internal service discovery endpoint for API Gateway service"
  value       = module.platform.api_gateway_endpoint
}

output "billing_app_endpoint" {
  description = "Internal service discovery endpoint for Billing Application service"
  value       = module.platform.billing_app_endpoint
}

output "alb_dns_name" {
  description = "DNS address of the Application Load Balancer"
  value       = module.platform.alb_dns_name
}

output "api_gateway_url" {
  description = "Public invocation URL for the API Gateway"
  value       = module.platform.api_gateway_url
}

output "user_pool_id" {
  description = "Cognito User Pool ID"
  value       = module.platform.user_pool_id
}

output "user_pool_client_id" {
  description = "Cognito App Client ID"
  value       = module.platform.user_pool_client_id
}

output "environment" {
  description = "Deployment environment"
  value       = module.platform.environment
}

output "region" {
  description = "AWS region for this deployment"
  value       = module.platform.region
}

output "ecs_cluster_name" {
  description = "ECS cluster for application deployment commands"
  value       = module.platform.ecs_cluster_name
}

output "application_service_names" {
  description = "ECS service names keyed by application"
  value       = module.platform.application_service_names
}
