resource "aws_ssm_parameter" "billing_db_password" {
  name        = "${var.secret_path_prefix}/billing_db/password"
  description = "PostgreSQL container password"
  type        = "SecureString"
  value       = var.billing_db_password

  lifecycle {
    ignore_changes = [value]
  }

  tags = {
    Name = "${var.project_name}-billing-db-password"
  }
}

resource "aws_ssm_parameter" "inventory_db_password" {
  name        = "${var.secret_path_prefix}/inventory_db/password"
  description = "PostgreSQL container password"
  type        = "SecureString"
  value       = var.inventory_db_password

  lifecycle {
    ignore_changes = [value]
  }

  tags = {
    Name = "${var.project_name}-inventory-db-password"
  }
}

resource "aws_ssm_parameter" "rabbitmq_password" {
  name        = "${var.secret_path_prefix}/rabbitmq/password"
  description = "RabbitMQ AMQP Connection Password"
  type        = "SecureString"
  value       = var.rabbitmq_password

  lifecycle {
    ignore_changes = [value]
  }

  tags = {
    Name = "${var.project_name}-rabbitmq-password"
  }
}
