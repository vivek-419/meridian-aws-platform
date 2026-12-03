#checkov:skip=CKV_AWS_35:CloudTrail logs are encrypted with aws_kms_key.data
#checkov:skip=CKV2_AWS_10:CloudWatch Logs integration omitted for CloudTrail to stay within $20-30 cost guardrail (logs go to S3)
resource "aws_cloudtrail" "main" {
  name                          = "meridian-audit-trail"
  s3_bucket_name                = aws_s3_bucket.logs.id
  s3_key_prefix                 = "cloudtrail"
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.data.arn

  depends_on = [aws_s3_bucket_policy.logs]
}
