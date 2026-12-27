variable "edge_domain_name" {
  type    = string
  default = "sai-mlops-platform.com"
}

# CloudFront strictly requires ACM certificates in us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

# 1. ROUTE 53: Public Hosted Zone
resource "aws_route53_zone" "edge_zone" {
  name = var.edge_domain_name
}

# 2. ACM (us-east-1): TLS Certificate for CloudFront Global Edge
resource "aws_acm_certificate" "cloudfront_edge_cert" {
  provider          = aws.us_east_1
  domain_name       = "www.${var.edge_domain_name}"
  validation_method = "DNS"
  lifecycle { create_before_destroy = true }
}

# 3. ACM (ap-southeast-2): Regional TLS Certificate for EKS ALB Origin
resource "aws_acm_certificate" "alb_origin_cert" {
  domain_name       = "origin.${var.edge_domain_name}"
  validation_method = "DNS"
  lifecycle { create_before_destroy = true }
}

# 4. AMAZON COGNITO: User Pool, App Client & Hosted Login Domain
resource "aws_cognito_user_pool" "ai_users" {
  name                     = "eks-mlops-ai-user-pool"
  auto_verified_attributes = ["email"]

  password_policy {
    minimum_length    = 8
    require_lowercase = true
    require_numbers   = true
    require_symbols   = true
    require_uppercase = true
  }
}

resource "aws_cognito_user_pool_client" "ai_gateway_client" {
  name                                 = "eks-mlops-gateway-client"
  user_pool_id                         = aws_cognito_user_pool.ai_users.id
  generate_secret                      = true
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid", "email", "profile"]
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = ["https://www.${var.edge_domain_name}/oauth2/idpresponse"]
}

resource "aws_cognito_user_pool_domain" "ai_auth_domain" {
  domain       = "eks-mlops-auth-${data.aws_caller_identity.current.account_id}"
  user_pool_id = aws_cognito_user_pool.ai_users.id
}

# 5. AWS WAFv2 (REGIONAL): Layer-7 Firewall Attached to EKS ALB
resource "aws_wafv2_web_acl" "eks_alb_waf" {
  name        = "eks-mlops-alb-waf"
  description = "OWASP Top 10 and rate-limit protection for EKS AI Gateway ALB"
  scope       = "REGIONAL"

  default_action { allow {} }

  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 1
    override_action { none {} }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "AWSManagedRulesCommonRuleSet"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "APIRateLimitPerIP"
    priority = 2
    action { block {} }
    statement {
      rate_based_statement {
        limit              = 1000
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "APIRateLimitPerIP"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "eks-mlops-alb-waf"
    sampled_requests_enabled   = true
  }
}

# 6. AMAZON CLOUDFRONT: Global Edge CDN Fronting the EKS ALB Origin
resource "aws_cloudfront_distribution" "ai_global_edge" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "Global Edge CDN for EKS MLOps & LLMOps AI Platform"
  price_class     = "PriceClass_200"

  origin {
    domain_name = "origin.${var.edge_domain_name}"
    origin_id   = "eks-alb-origin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    allowed_methods  = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "eks-alb-origin"

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Host", "Origin"]
      cookies { forward = "all" }
    }

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 0
    max_ttl                = 0
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

output "edge_cognito_user_pool_arn" { value = aws_cognito_user_pool.ai_users.arn }
output "edge_cognito_client_id"     { value = aws_cognito_user_pool_client.ai_gateway_client.id }
output "edge_wafv2_web_acl_arn"     { value = aws_wafv2_web_acl.eks_alb_waf.arn }
output "edge_cloudfront_domain"     { value = aws_cloudfront_distribution.ai_global_edge.domain_name }
