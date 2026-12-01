terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Discover available Availability Zones
data "aws_availability_zones" "available" {
  state = "available"
}

# Create the staging network
module "network" {
  source = "../../modules/network"

  name     = "ea-foods-${var.environment}"
  vpc_cidr = var.vpc_cidr

  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    2
  )

  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  database_subnet_cidrs = var.database_subnet_cidrs

  enable_nat_gateway = true
  single_nat_gateway = true

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
# Create security groups for the application, EKS nodes, and database
module "security" {
  source = "../../modules/security"

  name   = "ea-foods-${var.environment}"
  vpc_id = module.network.vpc_id

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
module "database" {
  source = "../../modules/database"

  name = "ea-foods-${var.environment}"

  database_subnet_ids   = module.network.database_subnet_ids
  rds_security_group_id = module.security.rds_security_group_id

  db_name         = "orders_db"
  master_username = "orders_admin"

  instance_class = "db.t3.micro"

  allocated_storage       = 20
  backup_retention_period = 7

  multi_az            = false
  deletion_protection = false
  skip_final_snapshot = true

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
module "ecr" {
  source = "../../modules/ecr"

  name = "ea-foods-${var.environment}"

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}


module "eks" {
  source = "../../modules/eks"

  name                        = "ea-foods-${var.environment}"
  private_subnet_ids          = module.network.private_subnet_ids
  eks_nodes_security_group_id = module.security.eks_nodes_security_group_id

  kubernetes_version          = "1.33"
  cluster_public_access_cidrs = var.cluster_public_access_cidrs
  instance_types              = ["t3.medium"]

  desired_size = 2
  min_size     = 1
  max_size     = 3

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
# CloudWatch logs, Container Insights, and operational alarms
module "monitoring" {
  source = "../../modules/monitoring"

  name         = "ea-foods-${var.environment}"
  cluster_name = module.eks.cluster_name

  log_retention_days = 30

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
module "acm" {
  source = "../../modules/acm"

  domain_name     = var.domain_name
  route53_zone_id = var.route53_zone_id

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
module "orders_api_iam" {
  source = "../../modules/app-iam"

  name            = "ea-foods-${var.environment}"
  cluster_name    = module.eks.cluster_name
  namespace       = "ea-foods-${var.environment}"
  service_account = "orders-api"
  secret_arn      = module.database.master_user_secret_arn

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}