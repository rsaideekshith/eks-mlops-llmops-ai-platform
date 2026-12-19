provider "kubectl" {
  host                   = aws_eks_cluster.main.endpoint
  cluster_ca_certificate = base64decode(aws_eks_cluster.main.certificate_authority[0].data)
  load_config_file       = false

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.main.name, "--region", var.region]
  }
}

# --- Day-0 Karpenter EC2NodeClass (Hardened with IMDSv2 Hop-Limit=1 & Encrypted EBS) ---
resource "kubectl_manifest" "karpenter_node_class" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata   = { name = "default" }
    spec = {
      amiFamily                = "AL2023"
      role                     = aws_iam_role.eks_nodes.name
      associatePublicIPAddress = false
      amiSelectorTerms         = [{ alias = "al2023@latest" }]
      subnetSelectorTerms      = [{ tags = { "karpenter.sh/discovery" = aws_eks_cluster.main.name } }]
      securityGroupSelectorTerms = [{ tags = { "karpenter.sh/discovery" = aws_eks_cluster.main.name } }]
      metadataOptions = {
        httpEndpoint            = "enabled"
        httpProtocolIPv6        = "disabled"
        httpPutResponseHopLimit = 1
        httpTokens              = "required"
      }
      blockDeviceMappings = [{
        deviceName = "/dev/xvda"
        ebs = {
          deleteOnTermination = true
          volumeSize          = "30Gi"
          volumeType          = "gp3"
          encrypted           = true
        }
      }]
    }
  })

  depends_on = [helm_release.karpenter]
}

# --- Day-0 Karpenter NodePool (Spot + On-Demand FinOps Consolidation) ---
resource "kubectl_manifest" "karpenter_node_pool" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata   = { name = "default" }
    spec = {
      template = {
        spec = {
          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "default"
          }
          requirements = [
            { key = "kubernetes.io/arch", operator = "In", values = ["amd64"] },
            { key = "karpenter.sh/capacity-type", operator = "In", values = ["spot", "on-demand"] },
            { key = "karpenter.k8s.aws/instance-family", operator = "In", values = ["m7i-flex", "c7i-flex", "t3"] },
            { key = "karpenter.k8s.aws/instance-size", operator = "In", values = ["medium", "large"] }
          ]
        }
      }
      limits = { cpu = "8", memory = "16Gi" }
      disruption = {
        consolidationPolicy = "WhenEmptyOrUnderutilized"
        consolidateAfter    = "30s"
      }
    }
  })

  depends_on = [kubectl_manifest.karpenter_node_class]
}

# --- Day-0 Argo CD Root App-of-Apps (Triggers All 4 GitOps Sync Waves Automatically) ---
resource "kubectl_manifest" "argocd_root_app" {
  yaml_body = file("${path.module}/../../gitops/root-app.yaml")

  depends_on = [helm_release.argocd, kubectl_manifest.karpenter_node_pool]
}
