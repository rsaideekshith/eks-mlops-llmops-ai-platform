output "cluster_name" {
  value = aws_eks_cluster.main.name
}

output "oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.eks.arn
}

output "karpenter_node_iam_role_name" {
  value = aws_iam_role.eks_nodes.name
}

output "karpenter_irsa_role_arn" {
  value = aws_iam_role.karpenter_controller.arn
}

output "external_secrets_irsa_role_arn" {
  value = aws_iam_role.external_secrets.arn
}

output "secrets_manager_name" {
  value = aws_secretsmanager_secret.app_secret.name
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.main.name}"
}
