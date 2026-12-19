resource "aws_security_group" "eks_cluster" {
  name        = "${var.cluster_name}-cluster-sg"
  description = "EKS Control Plane communication with worker nodes"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.cluster_name}-cluster-sg"
  }
}

resource "aws_security_group" "eks_nodes" {
  name        = "${var.cluster_name}-nodes-sg"
  description = "Security group for all EKS managed and Karpenter worker nodes"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name                     = "${var.cluster_name}-nodes-sg"
    "karpenter.sh/discovery" = var.cluster_name
  }
}

# Rules referencing the other SG live in standalone resources to avoid a
# dependency cycle between the two security groups.

resource "aws_security_group_rule" "cluster_ingress_nodes_https" {
  description              = "Allow worker nodes to communicate with Kubernetes API server"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_cluster.id
  source_security_group_id = aws_security_group.eks_nodes.id
}

resource "aws_security_group_rule" "cluster_egress_all" {
  description       = "Allow control plane egress to worker nodes and AWS APIs"
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  security_group_id = aws_security_group.eks_cluster.id
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "nodes_ingress_self" {
  description       = "Allow all intra-cluster node-to-node and pod-to-pod traffic"
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  security_group_id = aws_security_group.eks_nodes.id
  self              = true
}

resource "aws_security_group_rule" "nodes_ingress_cluster_kubelet" {
  description              = "Allow EKS control plane to reach kubelets and webhooks"
  type                     = "ingress"
  from_port                = 1025
  to_port                  = 65535
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_nodes.id
  source_security_group_id = aws_security_group.eks_cluster.id
}

resource "aws_security_group_rule" "nodes_ingress_cluster_https" {
  description              = "Allow EKS control plane HTTPS calls to webhook pods"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_nodes.id
  source_security_group_id = aws_security_group.eks_cluster.id
}

resource "aws_security_group_rule" "nodes_egress_all" {
  description       = "Allow worker nodes outbound access via NAT Gateway"
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  security_group_id = aws_security_group.eks_nodes.id
  cidr_blocks       = ["0.0.0.0/0"]
}