output "orders_repository_url" {
  description = "ECR repository URL for orders-api"
  value       = aws_ecr_repository.orders.repository_url
}

output "notify_repository_url" {
  description = "ECR repository URL for notify-svc"
  value       = aws_ecr_repository.notify.repository_url
}

output "orders_repository_arn" {
  value = aws_ecr_repository.orders.arn
}

output "notify_repository_arn" {
  value = aws_ecr_repository.notify.arn
}
