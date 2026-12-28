locals {
  region     = "us-east-1"
  trail_name = "account"

  # The account ID keeps the name globally unique without writing it into this
  # public repository.
  log_bucket_name = "bsoyka-cloudtrail-${local.account_id}"

  # Days a log file is kept. The bucket is versioned, so an expired or deleted
  # file then stays for this many days again as a noncurrent version.
  log_retention_days = 400

  # The monthly amount the alerts are measured against, in US dollars. Set this
  # yourself: all of my AWS is estimated at roughly $15 to $30 a month.
  monthly_budget_usd = "30"
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # Built by hand because the bucket policy has to name the trail before the
  # trail exists: CloudTrail checks the policy when the trail is created.
  trail_arn = "arn:aws:cloudtrail:${local.region}:${local.account_id}:trail/${local.trail_name}"
}
