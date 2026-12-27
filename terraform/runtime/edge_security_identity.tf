variable "edge_domain_name" {
  type        = string
  description = "Apex domain for the public edge (CloudFront at www., ALB origin at origin.)"
  default     = "sai-mlops-platform.com"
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

# Each cert covers exactly one domain, so one() yields its single validation option.
resource "aws_route53_record" "cloudfront_edge_cert_validation" {
  zone_id         = aws_route53_zone.edge_zone.zone_id
  allow_overwrite = true
  name            = one(aws_acm_certificate.cloudfront_edge_cert.domain_validation_options).resource_record_name
  type            = one(aws_acm_certificate.cloudfront_edge_cert.domain_validation_options).resource_record_type
  records         = [one(aws_acm_certificate.cloudfront_edge_cert.domain_validation_options).resource_record_value]
  ttl             = 60
}

resource "aws_acm_certificate_validation" "cloudfront_edge_cert" {
  provider                = aws.us_east_1
  certificate_arn         = aws_acm_certificate.cloudfront_edge_cert.arn
  validation_record_fqdns = [aws_route53_record.cloudfront_edge_cert_validation.fqdn]
}

# 3. ACM (ap-southeast-2): Regional TLS Certificate for EKS ALB Origin
resource "aws_acm_certificate" "alb_origin_cert" {
  domain_name       = "origin.${var.edge_domain_name}"
  validation_method = "DNS"
  lifecycle { create_before_destroy = true }
}

resource "aws_route53_record" "alb_origin_cert_validation" {
  zone_id         = aws_route53_zone.edge_zone.zone_id
  allow_overwrite = true
  name            = one(aws_acm_certificate.alb_origin_cert.domain_validation_options).resource_record_name
  type            = one(aws_acm_certificate.alb_origin_cert.domain_validation_options).resource_record_type
  records         = [one(aws_acm_certificate.alb_origin_cert.domain_validation_options).resource_record_value]
  ttl             = 60
}

resource "aws_acm_certificate_validation" "alb_origin_cert" {
  certificate_arn         = aws_acm_certificate.alb_origin_cert.arn
  validation_record_fqdns = [aws_route53_record.alb_origin_cert_validation.fqdn]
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

# 5. AWS WAFv2 (REGIONAL) is declared in waf.tf (aws_wafv2_web_acl.eks_alb_waf,
#    gated by var.enable_waf). Do not redeclare it here.

# 6. AMAZON CLOUDFRONT: Global Edge CDN Fronting the EKS ALB Origin
resource "aws_cloudfront_distribution" "ai_global_edge" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "Global Edge CDN for EKS MLOps & LLMOps AI Platform"
  price_class     = "PriceClass_200"
  aliases         = ["www.${var.edge_domain_name}"]

  # origin.<domain> -> ALB record is owned by the in-cluster LB controller / external-dns.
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
    acm_certificate_arn      = aws_acm_certificate_validation.cloudfront_edge_cert.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}

# 7. ROUTE 53: www.<domain> -> CloudFront (A + AAAA alias)
resource "aws_route53_record" "www_edge" {
  for_each = toset(["A", "AAAA"])

  zone_id = aws_route53_zone.edge_zone.zone_id
  name    = "www.${var.edge_domain_name}"
  type    = each.key

  alias {
    name                   = aws_cloudfront_distribution.ai_global_edge.domain_name
    zone_id                = aws_cloudfront_distribution.ai_global_edge.hosted_zone_id
    evaluate_target_health = false
  }
}

output "edge_route53_name_servers" {
  value = aws_route53_zone.edge_zone.name_servers
}

output "edge_cognito_user_pool_arn" {
  value = aws_cognito_user_pool.ai_users.arn
}

output "edge_cognito_client_id" {
  value = aws_cognito_user_pool_client.ai_gateway_client.id
}

output "edge_cognito_user_pool_domain" {
  value = aws_cognito_user_pool_domain.ai_auth_domain.domain
}

output "edge_alb_origin_cert_arn" {
  value = aws_acm_certificate_validation.alb_origin_cert.certificate_arn
}

output "edge_cloudfront_domain" {
  value = aws_cloudfront_distribution.ai_global_edge.domain_name
}
