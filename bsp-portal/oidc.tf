# GitHub Actions signs in to AWS with a short-lived token to deploy staging, so
# no access key for deploys exists anywhere.
#
# The account already has its GitHub OIDC provider (an account can hold only
# one per URL), made outside this repo, so it is looked up here and not
# managed. Its audience list has to include sts.amazonaws.com, which is what
# aws-actions/configure-aws-credentials asks for.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# Staging: assumed only by a job in bsoyka/bsp-portal that runs in the GitHub
# environment "staging".
data "aws_iam_policy_document" "deploy_trust_staging" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:bsoyka@37779854/bsp-portal@1502584020:environment:staging"]
    }
  }
}

# Production: not reachable from GitHub at all. GitHub only offers required
# reviewers on a private repo to Enterprise accounts, so there is no way to
# put my approval in front of a workflow. I deploy production myself, from an
# IAM Identity Center session: the trust below admits only this account's
# Identity Center roles, and of those only one whose own permissions allow
# sts:AssumeRole on this role (the admin permission set; not read-only).
data "aws_iam_policy_document" "deploy_trust_production" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.account_id}:root"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:PrincipalArn"
      values   = ["arn:aws:iam::${local.account_id}:role/aws-reserved/sso.amazonaws.com/*"]
    }
  }
}

locals {
  deploy_trust = {
    staging    = data.aws_iam_policy_document.deploy_trust_staging.json
    production = data.aws_iam_policy_document.deploy_trust_production.json
  }
}

resource "aws_iam_role" "deploy" {
  for_each = local.environments

  name                 = "bsp-portal-${each.key}-deploy"
  path                 = "/bsp-portal/"
  description          = "Deploys of ${local.repo} to ${each.key}."
  assume_role_policy   = local.deploy_trust[each.key]
  permissions_boundary = aws_iam_policy.deploy_boundary[each.key].arn
  max_session_duration = 3600
}
