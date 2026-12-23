locals {
  repo   = "bsoyka/bsp-portal"
  region = "us-east-1"

  state_bucket = "bsoyka-tfstate"

  # One deploy role per environment. Everything an environment owns is named
  # with its prefix or, where AWS has no names in ARNs, tagged
  # Project = bsp-portal and Environment = <key>. Runtime secrets live under
  # <parameter_path>secrets/ and are put there by hand, never by a deploy.
  environments = {
    staging = {
      prefix         = "bsp-staging-"
      parameter_path = "/bsp-portal/staging/"
      state_prefix   = "bsp-portal/staging/"
    }
    production = {
      prefix         = "bsp-prod-"
      parameter_path = "/bsp-portal/production/"
      state_prefix   = "bsp-portal/production/"
    }
  }

  # The portal's sending subdomain and its bounce (MAIL FROM) host.
  mail_domain      = "mail.soyka.photos"
  mail_from_domain = "bounce.mail.soyka.photos"

  # The same for newsletters, kept apart so their reputation is their own.
  news_domain      = "news.soyka.photos"
  news_from_domain = "bounce.news.soyka.photos"

  # Where a staging function may send mail: the SES mailbox simulator and my
  # own addresses. SES's sandbox is per account, not per environment, so this
  # is what keeps staging from emailing a real client.
  staging_recipients = [
    "*@simulator.amazonses.com",
    "*@bensoyka.com",
    "*@soyka.photos",
  ]

  soyka_photos_zone_id = "a3168e7d47d4847280fcac3844083f68"
  bensoyka_net_zone_id = "6ac1357287b194d175ad14a29af29a18"
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  iam_path   = { for env, e in local.environments : env => "/bsp-portal/${env}/" }
}
