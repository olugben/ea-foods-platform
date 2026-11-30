
output "load_balancer_controller_release" {
  description = "AWS Load Balancer Controller Helm release"
  value       = helm_release.aws_load_balancer_controller.name
}

output "load_balancer_controller_chart_version" {
  description = "AWS Load Balancer Controller chart version"
  value       = helm_release.aws_load_balancer_controller.version
}
