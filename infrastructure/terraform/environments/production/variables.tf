variable "aws_region" {
  description = "AWS region for production infrastructure"
  type        = string
  default     = "eu-north-1"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "production"
}

variable "vpc_cidr" {
  description = "Production VPC CIDR range"
  type        = string
}

variable "public_subnet_cidrs" {
  description = "Production public subnet CIDRs"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Production private application subnet CIDRs"
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "Production private database subnet CIDRs"
  type        = list(string)
}

variable "cluster_public_access_cidrs" {
  description = "Trusted IP ranges allowed to access the EKS API"
  type        = list(string)
  default     = []
}
