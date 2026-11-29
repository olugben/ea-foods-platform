output "alb_security_group_id" {
  description = "Security group ID for the application load balancer"
  value       = aws_security_group.alb.id
}

output "eks_nodes_security_group_id" {
  description = "Security group ID for EKS worker nodes"
  value       = aws_security_group.eks_nodes.id
}

output "rds_security_group_id" {
  description = "Security group ID for the RDS database"
  value       = aws_security_group.rds.id
}
