# The most any function role in an environment can ever be given. A deploy has
# to attach this boundary to every role it makes (deploy-policy.tf), so code
# shipped from a pull request cannot grant itself more than this, whatever
# policy it writes for itself.
#
# Each function's own policy is much narrower and lives in bsoyka/bsp-portal.
data "aws_iam_policy_document" "function_boundary" {
  for_each = local.environments

  statement {
    sid = "OwnData"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:BatchGetItem",
      "dynamodb:Query",
      "dynamodb:PutItem",
      "dynamodb:UpdateItem",
      "dynamodb:DeleteItem",
      "dynamodb:BatchWriteItem",
      "dynamodb:TransactGetItems",
      "dynamodb:TransactWriteItems",
      "dynamodb:ConditionCheckItem",
      "dynamodb:DescribeTable",
    ]
    resources = [
      "arn:aws:dynamodb:${local.region}:${local.account_id}:table/${each.value.prefix}*",
    ]
  }

  statement {
    sid = "OwnBuckets"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:PutObjectRetention",
      "s3:GetObjectRetention",
      "s3:ListBucket",
    ]
    resources = [
      "arn:aws:s3:::${each.value.prefix}*",
    ]
  }

  # The only files a function may ever delete: proofs and zips in the photos
  # bucket, which can be made again. Never a final photo, a signed document, or
  # a receipt. The bucket keeps what was deleted for 30 days.
  statement {
    sid     = "DeleteProofsAndZips"
    actions = ["s3:DeleteObject"]
    resources = [
      for folder in ["incoming/proofs", "photos/proofs", "photos/zips"] :
      "arn:aws:s3:::${each.value.prefix}photos-*/${folder}/*"
    ]
  }

  statement {
    sid       = "OwnLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/lambda/${each.value.prefix}*:*"]
  }

  # The one narrow call between functions (the client function asking another
  # to add a tip or a promo code).
  statement {
    sid       = "OwnFunctions"
    actions   = ["lambda:InvokeFunction"]
    resources = ["arn:aws:lambda:${local.region}:${local.account_id}:function:${each.value.prefix}*"]
  }

  # Mail that came in, and what was attached to it. The hourly job
  # (bsoyka/bsp-portal) deletes files a year after their session, and both once
  # someone is marked under 13. Nothing else in that bucket.
  statement {
    sid     = "DeleteMailFiles"
    actions = ["s3:DeleteObject"]
    resources = [
      "arn:aws:s3:::${each.value.prefix}mail-*/files/*",
      "arn:aws:s3:::${each.value.prefix}mail-*/raw/*",
    ]
  }

  statement {
    sid       = "OwnSchedules"
    actions   = ["scheduler:CreateSchedule", "scheduler:UpdateSchedule", "scheduler:DeleteSchedule", "scheduler:GetSchedule"]
    resources = ["arn:aws:scheduler:${local.region}:${local.account_id}:schedule/${each.value.prefix}*/*"]
  }

  # Creating or updating a schedule means handing Scheduler the role it runs
  # the target as. Only this environment's roles, and only to Scheduler.
  statement {
    sid       = "PassRoleToScheduler"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${local.account_id}:role${local.iam_path[each.key]}*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["scheduler.amazonaws.com"]
    }
  }

  # Settings and runtime secrets, this environment's only. KMS is the
  # account's default Parameter Store key, usable only through Parameter Store.
  statement {
    sid       = "OwnParameters"
    actions   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
    resources = ["arn:aws:ssm:${local.region}:${local.account_id}:parameter${each.value.parameter_path}*"]
  }

  statement {
    sid       = "DecryptOwnParameters"
    actions   = ["kms:Decrypt"]
    resources = ["arn:aws:kms:${local.region}:${local.account_id}:alias/aws/ssm", "arn:aws:kms:${local.region}:${local.account_id}:key/*"]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${local.region}.amazonaws.com"]
    }
  }

  # Mail from the portal's two sending subdomains only. Which functions may use
  # the newsletters' one is narrower, and is set in bsoyka/bsp-portal.
  statement {
    sid       = "SendMail"
    actions   = ["ses:SendEmail", "ses:SendRawEmail"]
    resources = [
      aws_sesv2_email_identity.portal.arn,
      aws_sesv2_email_identity.news.arn,
      "arn:aws:ses:${local.region}:${local.account_id}:configuration-set/${each.value.prefix}*",
      "arn:aws:ses:${local.region}:${local.account_id}:template/${each.value.prefix}*",
    ]
  }

  # Staging never emails a real client: only the SES simulator and my own
  # addresses. (SES's sandbox is per account, so it cannot do this job.)
  dynamic "statement" {
    for_each = each.key == "staging" ? [1] : []

    content {
      sid       = "StagingRecipientsOnly"
      effect    = "Deny"
      actions   = ["ses:SendEmail", "ses:SendRawEmail"]
      resources = ["*"]

      condition {
        test     = "ForAnyValue:StringNotLike"
        variable = "ses:Recipients"
        values   = local.staging_recipients
      }
    }
  }

  # No IAM beyond the one PassRole above. A boundary only allows what it lists,
  # so these denies are a second lock: they hold even if an allow is added by
  # mistake later. PassRole is left out of the first so the allowance works,
  # and the second closes it to every service but Scheduler.
  statement {
    sid    = "NoIam"
    effect = "Deny"
    actions = [
      "iam:Add*",
      "iam:Attach*",
      "iam:Change*",
      "iam:Create*",
      "iam:Deactivate*",
      "iam:Delete*",
      "iam:Detach*",
      "iam:Enable*",
      "iam:Put*",
      "iam:Remove*",
      "iam:Reset*",
      "iam:Set*",
      "iam:Tag*",
      "iam:Untag*",
      "iam:Update*",
      "iam:Upload*",
      "organizations:*",
      "account:*",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "NoPassRoleElsewhere"
    effect    = "Deny"
    actions   = ["iam:PassRole"]
    resources = ["*"]

    condition {
      test     = "StringNotEquals"
      variable = "iam:PassedToService"
      values   = ["scheduler.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "function_boundary" {
  for_each = local.environments

  name        = "bsp-portal-${each.key}-function-boundary"
  path        = "/bsp-portal/"
  description = "Permissions boundary every ${each.key} function role of ${local.repo} must carry."
  policy      = data.aws_iam_policy_document.function_boundary[each.key].json
}
