# GitHub Actions signs in to AWS with a short-lived token, so no access key
# for deploys exists anywhere.
#
# The account already has its GitHub OIDC provider (an account can hold only
# one per URL), made outside this repo, so it is looked up here and not
# managed. Its audience list has to include sts.amazonaws.com, which is what
# aws-actions/configure-aws-credentials asks for.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# Each role can be assumed only by a job in bsoyka/bsp-portal that runs in the
# GitHub environment of the same name. "production" has me as a required
# reviewer (set by hand in the repo's settings), so nothing reaches the
# production role without my approval.
data "aws_iam_policy_document" "deploy_trust" {
  for_each = local.environments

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
      values   = ["repo:${local.repo}:environment:${each.key}"]
    }
  }
}

resource "aws_iam_role" "deploy" {
  for_each = local.environments

  name                 = "bsp-portal-${each.key}-deploy"
  path                 = "/bsp-portal/"
  description          = "GitHub Actions deploys of ${local.repo} to ${each.key}."
  assume_role_policy   = data.aws_iam_policy_document.deploy_trust[each.key].json
  permissions_boundary = aws_iam_policy.deploy[each.key].arn
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "deploy" {
  for_each = local.environments

  role       = aws_iam_role.deploy[each.key].name
  policy_arn = aws_iam_policy.deploy[each.key].arn
}
