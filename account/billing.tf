# A monthly cost budget for the whole account that warns through SNS. The email
# subscription is made by hand (README.md), so no address is in this public
# repository.

# Left unencrypted: AWS Budgets can't publish to a topic encrypted with the
# AWS-managed SNS key, and a customer-managed key is billed monthly.
resource "aws_sns_topic" "billing" {
  name = "billing-alerts"
}

data "aws_iam_policy_document" "billing_topic" {
  statement {
    sid       = "BudgetsPublish"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.billing.arn]

    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_sns_topic_policy" "billing" {
  arn    = aws_sns_topic.billing.arn
  policy = data.aws_iam_policy_document.billing_topic.json
}

resource "aws_budgets_budget" "monthly" {
  name         = "monthly-cost"
  budget_type  = "COST"
  limit_amount = local.monthly_budget_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  # Spending has reached 80% of the amount.
  notification {
    comparison_operator       = "GREATER_THAN"
    threshold                 = 80
    threshold_type            = "PERCENTAGE"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.billing.arn]
  }

  # Spending has passed the amount.
  notification {
    comparison_operator       = "GREATER_THAN"
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.billing.arn]
  }

  # AWS expects the month to end over the amount.
  notification {
    comparison_operator       = "GREATER_THAN"
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
    notification_type         = "FORECASTED"
    subscriber_sns_topic_arns = [aws_sns_topic.billing.arn]
  }

  # AWS checks that it may publish when the notifications are created.
  depends_on = [aws_sns_topic_policy.billing]
}
