resource "aws_route53_zone" "sai_domain" {
  name = "sai-deployments.com"

  tags = {
    Project = "GoldenBoyProposal"
  }
}

resource "aws_acm_certificate" "sai_cert" {
  domain_name               = "sai-deployments.com"
  subject_alternative_names = ["*.sai-deployments.com"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Project = "GoldenBoyProposal"
    Domain  = "sai-deployments.com"
  }
}

resource "aws_route53_record" "sai_cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.sai_cert.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = aws_route53_zone.sai_domain.zone_id
}

