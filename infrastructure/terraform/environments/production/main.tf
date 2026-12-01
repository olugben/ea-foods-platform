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

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name = "ea-foods-${var.environment}"

  tags = {
    Project     = "ea-foods"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)

  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  database_subnet_cidrs = var.database_subnet_cidrs

  enable_nat_gateway = true
  single_nat_gateway = false

  tags = local.tags
}

module "security" {
  source = "../../modules/security"

  name   = local.name
  vpc_id = module.network.vpc_id

  tags = local.tags
}

module "database" {
  source = "../../modules/database"

  name                    = local.name
  database_subnet_ids     = module.network.database_subnet_ids
  rds_security_group_id   = module.security.rds_security_group_id
  instance_class          = "db.t3.small"
  allocated_storage       = 50
  backup_retention_period = 14

  multi_az                  = true
  deletion_protection       = true
  skip_final_snapshot       = false
  final_snapshot_identifier = "ea-foods-production-final-snapshot"

  tags = local.tags
}

module "ecr" {
  source = "../../modules/ecr"

  name = local.name
  tags = local.tags
}

module "eks" {
  source = "../../modules/eks"

  name                        = local.name
  private_subnet_ids          = module.network.private_subnet_ids
  eks_nodes_security_group_id = module.security.eks_nodes_security_group_id

  kubernetes_version     = "1.33"
  
  endpoint_public_access = true
  cluster_public_access_cidrs = var.cluster_public_access_cidrs
  instance_types              = ["t3.medium"]

  desired_size = 3
  min_size     = 2
  max_size     = 6

  tags = local.tags
}

module "monitoring" {
  source = "../../modules/monitoring"

  name               = local.name
  cluster_name       = module.eks.cluster_name
  log_retention_days = 90

  tags = local.tags
}
