output "vpc_id" {
  description = "Meridian VPC ID"
  value       = aws_vpc.main.id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "alb_dns_name" {
  description = "ALB DNS name for CloudFront origin"
  value       = aws_lb.api.dns_name
}

output "alb_origin_domain" {
  description = "Origin domain for CloudFront (origin.<domain> if custom domain, else ALB DNS)"
  value       = local.route53_zone_id != null ? aws_route53_record.origin[0].fqdn : aws_lb.api.dns_name
}

output "origin_verify_secret_arn" {
  description = "Secrets Manager ARN for X-Origin-Verify header"
  value       = aws_secretsmanager_secret.origin_verify.arn
}

output "rds_endpoint" {
  description = "RDS Postgres endpoint"
  value       = aws_db_instance.main.endpoint
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.main.name
}

output "ecs_api_service_name" {
  description = "ECS API service name"
  value       = aws_ecs_service.api.name
}

output "monitoring_instance_id" {
  description = "EC2 instance ID of the private monitoring host (for SSM port-forwarding)"
  value       = aws_instance.monitoring.id
}

output "monitoring_private_ip" {
  description = "Private IP of the monitoring host"
  value       = aws_instance.monitoring.private_ip
}
