output "application_log_group" {
  value = aws_cloudwatch_log_group.application.name
}

output "control_plane_log_group" {
  value = aws_cloudwatch_log_group.eks_control_plane.name
}

output "alarm_names" {
  value = [
    aws_cloudwatch_metric_alarm.alb_5xx.alarm_name,
    aws_cloudwatch_metric_alarm.node_cpu.alarm_name,
    aws_cloudwatch_metric_alarm.unhealthy_targets.alarm_name,
    aws_cloudwatch_metric_alarm.target_5xx.alarm_name
  ]
}
