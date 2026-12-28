output "trail_arn" {
  value = aws_cloudtrail.account.arn
}

output "bucket_name" {
  description = "Where CloudTrail writes its log files."
  value       = aws_s3_bucket.logs.bucket
}

output "topic_arn" {
  description = "Billing alerts. Subscribe an email address to it by hand (README.md)."
  value       = aws_sns_topic.billing.arn
}
