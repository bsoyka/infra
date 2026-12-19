# What a deploy may do, per environment. The same policy is attached to the
# deploy role and set as its permissions boundary, so attaching anything more
# to the role later cannot widen it.
#
# Three rules shape it:
#   1. Only this environment's resources: its name prefix, or its tags where
#      ARNs carry no name (CloudFront, API Gateway).
#   2. IAM only under this environment's path, and every role it makes must
#      carry the function boundary (function-boundary.tf).
#   3. No reading or writing runtime secrets, and nothing in the other
#      environment.
#
# The actions listed are what the spec's stack needs. If a deploy is refused
# for something legitimate, add it here in a pull request; do not widen a
# resource to "*".

locals {
  env_tags = {
    for env, e in local.environments : env => {
      project     = "bsp-portal"
      environment = env
    }
  }
}

data "aws_iam_policy_document" "deploy" {
  for_each = local.environments

  # Terraform state for this environment only.
  statement {
    sid       = "StateList"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${local.state_bucket}"]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${each.value.state_prefix}*"]
    }
  }

  statement {
    sid       = "StateObjects"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${local.state_bucket}/${each.value.state_prefix}*"]
  }

  # Resources whose ARNs carry a name: limited to this environment's prefix.
  statement {
    sid = "NamedResources"
    actions = [
      "lambda:*",
      "dynamodb:*",
      "s3:*",
      "logs:*",
      "cloudwatch:*",
      "sns:*",
      "events:*",
      "scheduler:*",
      "wafv2:*",
    ]
    resources = [
      "arn:aws:lambda:${local.region}:${local.account_id}:function:${each.value.prefix}*",
      "arn:aws:lambda:${local.region}:${local.account_id}:layer:${each.value.prefix}*",
      "arn:aws:dynamodb:${local.region}:${local.account_id}:table/${each.value.prefix}*",
      "arn:aws:s3:::${each.value.prefix}*",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/lambda/${each.value.prefix}*",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/bsp-portal/${each.key}/*",
      "arn:aws:cloudwatch:${local.region}:${local.account_id}:alarm:${each.value.prefix}*",
      "arn:aws:sns:${local.region}:${local.account_id}:${each.value.prefix}*",
      "arn:aws:events:${local.region}:${local.account_id}:rule/${each.value.prefix}*",
      "arn:aws:scheduler:${local.region}:${local.account_id}:schedule/${each.value.prefix}*/*",
      "arn:aws:scheduler:${local.region}:${local.account_id}:schedule-group/${each.value.prefix}*",
      "arn:aws:wafv2:us-east-1:${local.account_id}:global/webacl/${each.value.prefix}*/*",
      "arn:aws:wafv2:us-east-1:${local.account_id}:global/ipset/${each.value.prefix}*/*",
    ]
  }

  # Resources whose ARNs carry no name: created only with this environment's
  # tags, and changed only when they already carry them.
  statement {
    sid = "TaggedCreate"
    actions = [
      "cloudfront:CreateDistributionWithTags",
      "apigateway:POST",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = [local.env_tags[each.key].project]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [local.env_tags[each.key].environment]
    }
  }

  statement {
    sid = "TaggedManage"
    actions = [
      "cloudfront:*",
      "apigateway:*",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Project"
      values   = [local.env_tags[each.key].project]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [local.env_tags[each.key].environment]
    }
  }

  # CloudFront's supporting pieces cannot be tagged, and reads have no
  # resource to name. These hold no data and grant nothing by themselves.
  statement {
    sid = "UntaggableAndReadOnly"
    actions = [
      "cloudfront:*OriginAccessControl",
      "cloudfront:*ResponseHeadersPolicy",
      "cloudfront:*CachePolicy",
      "cloudfront:*OriginRequestPolicy",
      "cloudfront:*Function",
      "cloudfront:Get*",
      "cloudfront:List*",
      "cloudfront:Describe*",
      "acm:Describe*",
      "acm:List*",
      "apigateway:GET",
      "wafv2:List*",
      "wafv2:Get*",
      "logs:DescribeLogGroups",
      "cloudwatch:Describe*",
      "cloudwatch:List*",
      "dynamodb:List*",
      "dynamodb:Describe*",
      "lambda:List*",
      "lambda:GetAccountSettings",
      "s3:ListAllMyBuckets",
      "sts:GetCallerIdentity",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "ses:Get*",
      "ses:List*",
    ]
    resources = ["*"]
  }

  # Mail: this environment's configuration sets and templates. The sending
  # identity itself is made in this module (ses.tf), not by a deploy.
  statement {
    sid     = "Mail"
    actions = ["ses:*"]
    resources = [
      "arn:aws:ses:${local.region}:${local.account_id}:configuration-set/${each.value.prefix}*",
      "arn:aws:ses:${local.region}:${local.account_id}:template/${each.value.prefix}*",
    ]
  }

  # Plain settings in Parameter Store. Secrets are under secrets/ and are
  # denied below.
  statement {
    sid       = "Settings"
    actions   = ["ssm:PutParameter", "ssm:GetParameter", "ssm:GetParameters", "ssm:DeleteParameter", "ssm:AddTagsToResource", "ssm:ListTagsForResource"]
    resources = ["arn:aws:ssm:${local.region}:${local.account_id}:parameter${each.value.parameter_path}config/*"]
  }

  statement {
    sid       = "SettingsDescribe"
    actions   = ["ssm:DescribeParameters"]
    resources = ["*"]
  }

  # IAM for the functions' own roles: only under this environment's path, and
  # only with the function boundary attached.
  statement {
    sid       = "FunctionRolesCreate"
    actions   = ["iam:CreateRole", "iam:PutRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:DeleteRolePolicy", "iam:PutRolePermissionsBoundary"]
    resources = ["arn:aws:iam::${local.account_id}:role${local.iam_path[each.key]}*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.function_boundary[each.key].arn]
    }
  }

  statement {
    sid = "FunctionRolesManage"
    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRoleDescription",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:DeleteRole",
    ]
    resources = ["arn:aws:iam::${local.account_id}:role${local.iam_path[each.key]}*"]
  }

  statement {
    sid       = "FunctionPolicies"
    actions   = ["iam:CreatePolicy", "iam:CreatePolicyVersion", "iam:DeletePolicyVersion", "iam:DeletePolicy", "iam:ListPolicyVersions", "iam:TagPolicy"]
    resources = ["arn:aws:iam::${local.account_id}:policy${local.iam_path[each.key]}*"]
  }

  statement {
    sid       = "PassFunctionRoles"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${local.account_id}:role${local.iam_path[each.key]}*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["lambda.amazonaws.com", "scheduler.amazonaws.com", "apigateway.amazonaws.com"]
    }
  }

  # Never, whatever else is attached: runtime secrets, the other environment,
  # the roles and boundaries made in this module, and removing a boundary.
  statement {
    sid     = "DenySecrets"
    effect  = "Deny"
    actions = ["ssm:GetParameter*", "ssm:PutParameter", "ssm:DeleteParameter*", "ssm:GetParameterHistory"]
    resources = concat(
      ["arn:aws:ssm:${local.region}:${local.account_id}:parameter${each.value.parameter_path}secrets/*"],
      [for env, e in local.environments : "arn:aws:ssm:${local.region}:${local.account_id}:parameter${e.parameter_path}*" if env != each.key],
    )
  }

  statement {
    sid       = "DenyFoundation"
    effect    = "Deny"
    actions   = ["iam:*"]
    resources = [
      "arn:aws:iam::${local.account_id}:role/bsp-portal/bsp-portal-*-deploy",
      "arn:aws:iam::${local.account_id}:policy/bsp-portal/bsp-portal-*",
      data.aws_iam_openid_connect_provider.github.arn,
    ]
  }

  statement {
    sid       = "DenyDroppingBoundary"
    effect    = "Deny"
    actions   = ["iam:DeleteRolePermissionsBoundary"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "deploy" {
  for_each = local.environments

  name        = "bsp-portal-${each.key}-deploy"
  path        = "/bsp-portal/"
  description = "What a ${each.key} deploy of ${local.repo} may do. Also the deploy role's permissions boundary."
  policy      = data.aws_iam_policy_document.deploy[each.key].json
}
