# One origin access control per environment, for CloudFront to read that
# environment's private S3 buckets. It is here because its ARN carries neither
# a name nor tags, so a deploy cannot be limited to its own; a deploy gets no
# write on origin access controls and uses this one by ID (outputs.tf).
resource "aws_cloudfront_origin_access_control" "s3" {
  for_each = local.environments

  name                              = "${each.value.prefix}s3"
  description                       = "CloudFront to the ${each.key} buckets of ${local.repo}."
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}
