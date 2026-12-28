# account

Settings for the AWS account as a whole, not for any one project: a CloudTrail trail that records
what is done in the account, and a monthly budget that warns when the bill grows.
[bsoyka/bsp-portal](https://github.com/bsoyka/bsp-portal) needs both before it opens to clients.

## What is here

| File | Contents |
| --- | --- |
| `versions.tf` | Terraform and provider version constraints |
| `backend.tf` | S3 remote state (`bsoyka-tfstate/infra-account.tfstate`) |
| `providers.tf` | AWS provider (us-east-1, default tags) |
| `locals.tf` | Trail and bucket names, log retention, budget amount |
| `cloudtrail.tf` | The multi-region trail and the private bucket it writes to |
| `billing.tf` | The SNS topic for billing alerts and the monthly cost budget |
| `outputs.tf` | Trail ARN, bucket name, topic ARN |

## How it behaves

- The trail records management events, both reads and writes, from every region, with log file
  validation on. Data events, Insights, and CloudWatch Logs delivery are off because they cost
  money.
- Log files expire after 400 days. The bucket is versioned, so an expired or deleted file is kept
  for another 400 days as a noncurrent version before it is gone.
- Terraform refuses to destroy the log bucket (`prevent_destroy`).
- The budget covers the whole account, per calendar month. It sends to the `billing-alerts` topic
  when spending passes 80% of the amount, when it passes 100%, and when AWS forecasts that it
  will. Forecasts need about five weeks of billing history, so a new account gets none at first.

## What it costs

- CloudTrail: the first copy of management events is free. A second trail recording them would be
  billed.
- S3: cents, for storing and writing the log files.
- AWS Budgets: the first two budgets are free.
- SNS: email is free at this volume.

## Yours to decide

Both are in `locals.tf`:

- `monthly_budget_usd`: `30` for now. The estimate for all of my AWS is roughly $15 to $30 a
  month.
- `log_retention_days`: `400` for now.

## Prerequisites

`terraform` via `mise install`, and AWS credentials that can use `s3://bsoyka-tfstate` and manage
CloudTrail, S3, SNS, and Budgets.

## Apply

Sign in first:

```fish
aws sso login --profile admin
```

```fish
set -x AWS_PROFILE admin
```

Check for an existing trail. If one already records management events, this one would be a paid
second copy:

```fish
aws cloudtrail describe-trails --region us-east-1
```

```fish
cd ~/personal/infra/account
```

```fish
terraform init
```

```fish
terraform plan
```

The first plan should show **11 to add, 0 to change, 0 to destroy**: the trail; the bucket with
its public access block, ownership controls, encryption, versioning, lifecycle rules, and policy;
the SNS topic and its policy; and the budget.

```fish
terraform apply
```

## Subscribe to the alerts

Run these from this directory. The address is typed at the prompt, so it stays out of the
repository.

```fish
read --prompt-str "Email for billing alerts: " address
```

```fish
aws sns subscribe --topic-arn (terraform output -raw topic_arn) --protocol email --notification-endpoint $address --profile admin --region us-east-1
```

Then press the link in the confirmation email. Nothing is delivered until you do.

## Check that it worked

`IsLogging` should be `true`:

```fish
aws cloudtrail get-trail-status --name account --profile admin --region us-east-1
```

The subscription should have a full ARN, not `PendingConfirmation`:

```fish
aws sns list-subscriptions-by-topic --topic-arn (terraform output -raw topic_arn) --profile admin --region us-east-1
```

The budget is under Billing and Cost Management → Budgets. The account owner has access to it by
default. If the console refuses another role, turn on IAM access to billing information in the
account settings, signed in as root. CloudWatch's "Receive Billing Alerts" preference is only for
CloudWatch billing alarms, which this module doesn't use.
