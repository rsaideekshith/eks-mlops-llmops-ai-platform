output "ecr_repository_url" {
  value = aws_ecr_repository.demo_app.repository_url
}

output "velero_bucket_name" {
  description = "Velero backup bucket name. Empty when Velero is disabled."
  value       = local.velero_bucket_name
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_actions.arn
}
