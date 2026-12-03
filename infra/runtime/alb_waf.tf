# ---------------------------------------------------------------------------
# Origin Verify Secret (ALB forwards only when X-Origin-Verify matches)
# ---------------------------------------------------------------------------
resource "random_password" "origin_verify" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "origin_verify" {
  name                    = "meridian/origin-verify"
  kms_key_id              = local.kms_key_arn
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "origin_verify" {
  secret_id     = aws_secretsmanager_secret.origin_verify.id
  secret_string = random_password.origin_verify.result
}

# ---------------------------------------------------------------------------
# Application Load Balancer + Blue/Green Target Groups
# ---------------------------------------------------------------------------
#checkov:skip=CKV_AWS_150:Deletion protection disabled for ephemeral runtime teardown
#checkov:skip=CKV_AWS_91:ALB access logs omitted to avoid extra S3 log-delivery bucket policy complexity
resource "aws_lb" "api" {
  name                       = "meridian-api-alb"
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = aws_subnet.public[*].id
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "blue" {
  name        = "meridian-api-blue"
  port        = 8000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path                = "/api/healthz"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 15
    timeout             = 5
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "green" {
  name        = "meridian-api-green"
  port        = 8000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path                = "/api/healthz"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 15
    timeout             = 5
    matcher             = "200"
  }
}

# Primary listener: HTTPS if custom domain ACM cert exists, else HTTP (protected by X-Origin-Verify)
resource "aws_lb_listener" "prod" {
  load_balancer_arn = aws_lb.api.arn
  port              = local.acm_origin_cert_arn != null ? 443 : 80
  protocol          = local.acm_origin_cert_arn != null ? "HTTPS" : "HTTP"
  ssl_policy        = local.acm_origin_cert_arn != null ? "ELBSecurityPolicy-TLS13-1-2-2021-06" : null
  certificate_arn   = local.acm_origin_cert_arn

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "application/json"
      message_body = "{\"error\":\"Forbidden: direct ALB access blocked\"}"
      status_code  = "403"
    }
  }
}

resource "aws_lb_listener_rule" "origin_verify" {
  listener_arn = aws_lb_listener.prod.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.blue.arn
  }

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [random_password.origin_verify.result]
    }
  }
}

# Optional Route53 origin.<domain> alias when custom domain is enabled
resource "aws_route53_record" "origin" {
  count   = local.route53_zone_id != null ? 1 : 0
  zone_id = local.route53_zone_id
  name    = "origin"
  type    = "A"

  alias {
    name                   = aws_lb.api.dns_name
    zone_id                = aws_lb.api.zone_id
    evaluate_target_health = true
  }
}

# ---------------------------------------------------------------------------
# Regional WAFv2 (ALB + API Gateway stage)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-meridian"
  retention_in_days = 3
  kms_key_id        = local.kms_key_arn
}

resource "aws_wafv2_web_acl" "regional" {
  name        = "meridian-regional-waf"
  scope       = "REGIONAL"
  description = "Regional WAF for Meridian ALB and API Gateway"

  default_action {
    allow {}
  }

  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 10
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
      metric_name                = "CommonRuleSet"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "AWSManagedRulesSQLiRuleSet"
    priority = 20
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
      metric_name                = "SQLiRuleSet"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "RateLimitPerIP"
    priority = 30
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit              = 1000
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "RateLimitPerIP"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "meridian-regional-waf"
    sampled_requests_enabled   = true
  }
}

resource "aws_wafv2_web_acl_logging_configuration" "regional" {
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]
  resource_arn            = aws_wafv2_web_acl.regional.arn
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = aws_lb.api.arn
  web_acl_arn  = aws_wafv2_web_acl.regional.arn
}

resource "aws_wafv2_web_acl_association" "apigw" {
  resource_arn = local.api_gateway_stage_arn
  web_acl_arn  = aws_wafv2_web_acl.regional.arn
}
