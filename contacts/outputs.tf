output "certificate_arn" {
  description = "Validated certificate for contacts.bensoyka.net. Goes in bsoyka/contacts terraform.tfvars (certificate_arn)."
  value       = aws_acm_certificate_validation.contacts.certificate_arn
}
