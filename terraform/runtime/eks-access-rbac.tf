# --- 1. Karpenter Node Access ---
# EKS auto-creates an EC2_LINUX access entry for aws_iam_role.eks_nodes when the
# managed node group is created. Karpenter nodes share that role, so no explicit
# access entry is needed (declaring one here causes a 409 ResourceInUseException).

# --- 2. Least-Privilege Developer / CI Role & EKS Access Entry ---
resource "aws_iam_role" "platform_developer" {
  name = "${var.cluster_name}-developer-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_eks_access_entry" "platform_developer" {
  cluster_name      = aws_eks_cluster.main.name
  principal_arn     = aws_iam_role.platform_developer.arn
  user_name         = "platform-developer"
  kubernetes_groups = ["eks-edit-full-access-group"]
  type              = "STANDARD"
}

# --- 3. Bind Custom EKS Group to Built-In 'edit' ClusterRole (No cluster-admin!) ---
resource "kubectl_manifest" "developer_edit_binding" {
  yaml_body = <<-YAML
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: eks-edit-full-access-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: edit
subjects:
  - kind: Group
    name: eks-edit-full-access-group
    apiGroup: rbac.authorization.k8s.io
YAML

  depends_on = [aws_eks_access_entry.platform_developer]
}
