output "vpc_id" {
  description = "Staging VPC ID"
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Staging public subnet IDs"
  value       = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Staging private application subnet IDs"
  value       = module.network.private_subnet_ids
}

output "database_subnet_ids" {
  description = "Staging database subnet IDs"
  value       = module.network.database_subnet_ids
}
output "alb_security_group_id" {
  description = "Security group ID for the application load balancer"
  value       = module.security.alb_security_group_id
}

output "eks_nodes_security_group_id" {
  description = "Security group ID for EKS worker nodes"
  value       = module.security.eks_nodes_security_group_id
}

output "rds_security_group_id" {
  description = "Security group ID for RDS"
  value       = module.security.rds_security_group_id
}
output "db_endpoint" {
  description = "Staging RDS endpoint"
  value       = module.database.db_endpoint
}

output "db_name" {
  description = "Staging database name"
  value       = module.database.db_name
}

output "master_user_secret_arn" {
  description = "Secrets Manager ARN for RDS credentials"
  value       = module.database.master_user_secret_arn
}
output "orders_ecr_repository_url" {
  description = "ECR repository URL for orders-api"
  value       = module.ecr.orders_repository_url
}

output "notify_ecr_repository_url" {
  description = "ECR repository URL for notify-svc"
  value       = module.ecr.notify_repository_url
}
output "eks_cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.eks.cluster_endpoint
}

output "eks_node_group_name" {
  description = "EKS managed node group name"
  value       = module.eks.node_group_name
}
output "acm_certificate_arn" {
  value = module.acm.certificate_arn
}