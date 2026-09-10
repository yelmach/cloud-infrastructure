region               = "eu-west-2"
vpc_cidr             = "10.1.0.0/16"
public_subnet_cidrs  = ["10.1.10.0/24", "10.1.11.0/24"]
private_subnet_cidrs = ["10.1.20.0/24", "10.1.21.0/24"]
azs                  = ["eu-west-2a", "eu-west-2b"]

api_gateway_image = "helazzou/api-gateway-app:3eca1adefe24dfa35f5c4e6b3412107cfa7ef62d"
inventory_image   = "helazzou/inventory-app:b58d4217f231932a77e92fab33663f30e507b917"
billing_image     = "helazzou/billing-app:90a76fb204bdfaf07f86694da9535ee545fa898e"

