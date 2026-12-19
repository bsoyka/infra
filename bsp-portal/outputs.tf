output "deploy_role_arns" {
  description = "Deploy role per environment. Staging goes in the GitHub environment \"staging\" of bsoyka/bsp-portal as the variable AWS_DEPLOY_ROLE_ARN. Production is assumed by hand."
  value       = { for env, role in aws_iam_role.deploy : env => role.arn }
}

output "function_boundary_arns" {
  description = "Permissions boundary per environment. bsp-portal's Terraform sets it on every function role it creates."
  value       = { for env, policy in aws_iam_policy.function_boundary : env => policy.arn }
}

output "environments" {
  description = "Name prefix, Parameter Store path, IAM path, and state prefix per environment. bsp-portal's Terraform must follow these, or its deploys are refused."
  value = {
    for env, e in local.environments : env => merge(e, {
      iam_path = local.iam_path[env]
      tags     = { Project = "bsp-portal", Environment = env }
    })
  }
}

output "mail_identity_arn" {
  description = "The SES identity functions send from."
  value       = aws_sesv2_email_identity.portal.arn
}

output "certificate_arns" {
  description = "Validated certificate per hostname, for each site's CloudFront distribution."
  value       = { for host, v in aws_acm_certificate_validation.host : host => v.certificate_arn }
}

output "origin_access_control_ids" {
  description = "Origin access control per environment, for each distribution's S3 origins."
  value       = { for env, oac in aws_cloudfront_origin_access_control.s3 : env => oac.id }
}
