variable "enable_waf" {
  type        = bool
  description = "Provision AWS WAFv2 Web ACL for EKS ALB edge protection (set false in dev to avoid ~$6/mo WAF fee)"
  default     = false
}

resource "aws_wafv2_web_acl" "eks_alb_waf" {
  count       = var.enable_waf ? 1 : 0
  name        = "${var.cluster_name}-alb-waf"
  description = "Edge Layer-7 WAF protecting EKS ALB against OWASP Top 10, SQLi, and HTTP floods"
  scope       = "REGIONAL"

  default_action {
    allow {}
  }

  # Rule 1: Rate-Based Limiting (Blocks abusive IPs > 500 req/5min before Karpenter scales out)
  rule {
    name     = "rate-limit-per-ip"
    priority = 1

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = 500
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.cluster_name}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # Rule 2: AWS Managed Common Rule Set (OWASP Top 10, XSS, Path Traversal, Log4j)
  rule {
    name     = "aws-managed-common-rules"
    priority = 2

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.cluster_name}-common-rules"
      sampled_requests_enabled   = true
    }
  }

  # Rule 3: AWS Managed SQL Injection Protection
  rule {
    name     = "aws-managed-sqli-rules"
    priority = 3

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.cluster_name}-sqli-rules"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.cluster_name}-alb-waf"
    sampled_requests_enabled   = true
  }
}

output "waf_web_acl_arn" {
  value = var.enable_waf ? aws_wafv2_web_acl.eks_alb_waf[0].arn : "disabled"
}
