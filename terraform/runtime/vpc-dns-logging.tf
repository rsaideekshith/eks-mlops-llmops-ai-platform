variable "enable_vpc_dns_logging" {
  type        = bool
  description = "Enable Route 53 Resolver DNS Query Logging for VPC security forensics (set false in dev to avoid CloudWatch ingestion fees)"
  default     = false
}

resource "aws_cloudwatch_log_group" "vpc_dns_logs" {
  name              = "/aws/vpc/${var.cluster_name}-route53-dns-logs"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_resource_policy" "route53_resolver_query_log_policy" {
  policy_name = "${var.cluster_name}-route53-query-logging-policy"

  policy_document = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "route53resolver.amazonaws.com" }
      Action    = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource  = "${aws_cloudwatch_log_group.vpc_dns_logs.arn}:*"
    }]
  })
}

resource "aws_route53_resolver_query_log_config" "vpc_dns_logging" {
  count           = var.enable_vpc_dns_logging ? 1 : 0
  name            = "${var.cluster_name}-dns-query-log-config"
  destination_arn = aws_cloudwatch_log_group.vpc_dns_logs.arn

  depends_on = [aws_cloudwatch_log_resource_policy.route53_resolver_query_log_policy]
}

resource "aws_route53_resolver_query_log_config_association" "vpc_association" {
  count                        = var.enable_vpc_dns_logging ? 1 : 0
  resolver_query_log_config_id = aws_route53_resolver_query_log_config.vpc_dns_logging[0].id
  resource_id                  = aws_vpc.main.id
}
