variable "aws_region" {
  description = "AWS region for the staging environment"
  type        = string
}

variable "environment" {
  description = "Deployment environment name"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the staging VPC"
  type        = string
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDR ranges"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Private application subnet CIDR ranges"
  type        = list(string)

}

variable "database_subnet_cidrs" {
  description = "Private database subnet CIDR ranges"
  type        = list(string)
}
variable "cluster_public_access_cidrs" {
  description = "Admin IP ranges allowed to access the EKS API"
  type        = list(string)
}
variable "domain_name" {
  description = "Application domain for the ACM certificate"
  type        = string
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone ID for DNS validation"
  type        = string
}