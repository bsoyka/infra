# What a deploy may do, per environment, in three documents:
#
#   deploy           the allows, attached to the deploy role inline (it is too
#                    long for a managed policy's 6,144 characters)
#   deploy_denies    what a deploy may never do, merged into both of the others
#   deploy_boundary  the role's permissions boundary: the same denies plus a
#                    coarse ceiling, so attaching anything more to the role
#                    later cannot take it outside its environment
#
# Three rules shape them:
#   1. Only this environment's resources: its name prefix, or its tags where
#      ARNs carry no name (CloudFront distributions, API Gateway).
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

  # Every ARN pattern that names one of an environment's resources. IAM does
  # not allow a wildcard in an ARN's service field, so each service is listed.
  named_arns = {
    for env, e in local.environments : env => [
      "arn:aws:lambda:${local.region}:${local.account_id}:function:${e.prefix}*",
      "arn:aws:lambda:${local.region}:${local.account_id}:layer:${e.prefix}*",
      "arn:aws:dynamodb:${local.region}:${local.account_id}:table/${e.prefix}*",
      "arn:aws:s3:::${e.prefix}*",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/lambda/${e.prefix}*",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/bsp-portal/${env}/*",
      "arn:aws:cloudwatch:${local.region}:${local.account_id}:alarm:${e.prefix}*",
      "arn:aws:sns:${local.region}:${local.account_id}:${e.prefix}*",
      "arn:aws:events:${local.region}:${local.account_id}:rule/${e.prefix}*",
      "arn:aws:scheduler:${local.region}:${local.account_id}:schedule/${e.prefix}*/*",
      "arn:aws:scheduler:${local.region}:${local.account_id}:schedule-group/${e.prefix}*",
      "arn:aws:wafv2:us-east-1:${local.account_id}:global/webacl/${e.prefix}*/*",
      "arn:aws:wafv2:us-east-1:${local.account_id}:global/ipset/${e.prefix}*/*",
      "arn:aws:cloudfront::${local.account_id}:function/${e.prefix}*",
    ]
  }
}

data "aws_iam_policy_document" "deploy" {
  for_each = local.environments

  source_policy_documents = [data.aws_iam_policy_document.deploy_denies[each.key].json]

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
      "cloudfront:*",
    ]
    resources = local.named_arns[each.key]
  }

  # A firewall that uses AWS's own rule groups: CreateWebACL and UpdateWebACL
  # are also checked against this, which names no rule group and no
  # environment. It lets the role refer to AWS's rules, and nothing else.
  statement {
    sid       = "FirewallManagedRules"
    actions   = ["wafv2:CreateWebACL", "wafv2:UpdateWebACL"]
    resources = ["arn:aws:wafv2:us-east-1:${local.account_id}:global/managedruleset/*/*"]
  }

  # Resources whose ARNs carry no name: created only with this environment's
  # tags, and changed only when they already carry them.
  #
  # CloudFront authorizes CreateDistributionWithTags as CreateDistribution plus
  # TagResource, so both are allowed when the tags being set are this
  # environment's. API Gateway creates with POST on a collection; POST is also
  # how it tags, so creation is limited to the collection ARNs and tagging an
  # existing API falls under TaggedManage, which needs it to be ours already.
  statement {
    sid = "TaggedCreate"
    actions = [
      "cloudfront:CreateDistribution",
      "cloudfront:TagResource",
    ]
    resources = ["arn:aws:cloudfront::${local.account_id}:distribution/*"]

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
    sid     = "TaggedCreateApi"
    actions = ["apigateway:POST"]
    resources = [
      "arn:aws:apigateway:${local.region}::/apis",
      "arn:aws:apigateway:${local.region}::/domainnames",
    ]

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

  # Reads have no resource to name. Nothing here can change anything.
  #
  # CloudFront's origin access controls and its cache, origin request, and
  # response headers policies have neither names nor tags in their ARNs, so a
  # deploy gets no write on them at all: it uses the origin access control made
  # in cloudfront.tf and AWS's managed policies, and sets its own response
  # headers in a CloudFront Function it owns by name (NamedResources).
  statement {
    sid = "ReadOnly"
    actions = [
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
}

data "aws_iam_policy_document" "deploy_denies" {
  for_each = local.environments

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

  # A resource that already belongs to something else stays that way: no
  # action, tagging included, on a distribution or API whose Project tag is not
  # the portal's or whose Environment tag is the other environment's. Tagging
  # is how ownership is claimed, so this is what stops one environment (or this
  # project) from retagging its way into another's resources.
  statement {
    sid       = "DenyOtherProjects"
    effect    = "Deny"
    actions   = ["cloudfront:*", "apigateway:*"]
    resources = ["*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Project"
      values   = ["false"]
    }

    condition {
      test     = "StringNotEquals"
      variable = "aws:ResourceTag/Project"
      values   = [local.env_tags[each.key].project]
    }
  }

  statement {
    sid       = "DenyOtherEnvironments"
    effect    = "Deny"
    actions   = ["cloudfront:*", "apigateway:*"]
    resources = ["*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Environment"
      values   = ["false"]
    }

    condition {
      test     = "StringNotEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [local.env_tags[each.key].environment]
    }
  }

  statement {
    sid       = "DenyDroppingBoundary"
    effect    = "Deny"
    actions   = ["iam:DeleteRolePermissionsBoundary"]
    resources = ["*"]
  }
}

# The ceiling. Coarser than the allows above, but it keeps the three rules:
# this environment's names and tags, its IAM path, and every deny.
data "aws_iam_policy_document" "deploy_boundary" {
  for_each = local.environments

  source_policy_documents = [data.aws_iam_policy_document.deploy_denies[each.key].json]

  statement {
    sid = "NamedOrStateOnly"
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
      "ses:*",
      "ssm:*",
      "iam:*",
    ]
    resources = concat(local.named_arns[each.key], [
      "arn:aws:ses:${local.region}:${local.account_id}:configuration-set/${each.value.prefix}*",
      "arn:aws:ses:${local.region}:${local.account_id}:template/${each.value.prefix}*",
      "arn:aws:s3:::${local.state_bucket}",
      "arn:aws:s3:::${local.state_bucket}/${each.value.state_prefix}*",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/bsp-portal/${each.key}/*",
      "arn:aws:ssm:${local.region}:${local.account_id}:parameter${each.value.parameter_path}*",
      "arn:aws:iam::${local.account_id}:role${local.iam_path[each.key]}*",
      "arn:aws:iam::${local.account_id}:policy${local.iam_path[each.key]}*",
    ])
  }

  # A firewall that uses AWS's own rule groups: CreateWebACL and UpdateWebACL
  # are also checked against this, which names no rule group and no
  # environment. It lets the role refer to AWS's rules, and nothing else.
  statement {
    sid       = "FirewallManagedRules"
    actions   = ["wafv2:CreateWebACL", "wafv2:UpdateWebACL"]
    resources = ["arn:aws:wafv2:us-east-1:${local.account_id}:global/managedruleset/*/*"]
  }

  # Tag-scoped services and reads. The tag rules themselves are in the allows
  # and in the denies; here they only need to be possible.
  statement {
    sid = "TaggedAndReads"
    actions = [
      "cloudfront:*",
      "apigateway:*",
      "acm:Describe*",
      "acm:List*",
      "wafv2:Get*",
      "wafv2:List*",
      "logs:Describe*",
      "cloudwatch:Describe*",
      "cloudwatch:List*",
      "dynamodb:Describe*",
      "dynamodb:List*",
      "lambda:Get*",
      "lambda:List*",
      "s3:ListAllMyBuckets",
      "ses:Get*",
      "ses:List*",
      "ssm:DescribeParameters",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "sts:GetCallerIdentity",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deploy" {
  for_each = local.environments

  name   = "deploy"
  role   = aws_iam_role.deploy[each.key].name
  policy = data.aws_iam_policy_document.deploy[each.key].json
}

resource "aws_iam_policy" "deploy_boundary" {
  for_each = local.environments

  name        = "bsp-portal-${each.key}-deploy-boundary"
  path        = "/bsp-portal/"
  description = "Permissions boundary of the ${each.key} deploy role of ${local.repo}."
  policy      = data.aws_iam_policy_document.deploy_boundary[each.key].json
}
