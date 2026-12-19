locals {
  sg_prometheus_pod = "${var.cluster_name}-prometheus-pod-sg"
  sg_demo_app_pod   = "${var.cluster_name}-demo-app-pod-sg"
}

resource "aws_security_group" "prometheus_pod_sg" {
  name        = local.sg_prometheus_pod
  description = "Pod-level SG for Prometheus scraper pods"
  vpc_id      = aws_vpc.main.id

  tags = { Name = local.sg_prometheus_pod }
}

resource "aws_security_group" "demo_app_pod_sg" {
  name        = local.sg_demo_app_pod
  description = "Pod-level SG for FastAPI demo-app pods allowing Prometheus metrics scrape"
  vpc_id      = aws_vpc.main.id

  tags = { Name = local.sg_demo_app_pod }
}

resource "aws_vpc_security_group_ingress_rule" "demo_app_from_prometheus" {
  description                  = "Allow Prometheus pods to scrape FastAPI metrics on port 8000"
  security_group_id            = aws_security_group.demo_app_pod_sg.id
  referenced_security_group_id = aws_security_group.prometheus_pod_sg.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "prometheus_to_demo_app" {
  description                  = "Allow Prometheus pods outbound scrape to FastAPI on port 8000"
  security_group_id            = aws_security_group.prometheus_pod_sg.id
  referenced_security_group_id = aws_security_group.demo_app_pod_sg.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"
}

resource "kubectl_manifest" "demo_app_sgp" {
  depends_on = [aws_security_group.demo_app_pod_sg, aws_eks_addon.vpc_cni]
  yaml_body  = <<-YAML
apiVersion: vpcresources.k8s.aws/v1beta1
kind: SecurityGroupPolicy
metadata:
  name: demo-app-pod-sgp
  namespace: default
spec:
  podSelector:
    matchLabels:
      app: demo-app
  securityGroups:
    groupIds:
      - ${aws_security_group.demo_app_pod_sg.id}
YAML
}
