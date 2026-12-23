output "github_actions_role_arn" {
  value       = aws_iam_role.gha.arn
  description = "Set as GitHub repo variable AWS_ROLE_ARN"
}

output "sns_topic_arn" {
  value       = aws_sns_topic.alerts.arn
  description = "Set as GitHub repo variable SNS_TOPIC_ARN"
}
