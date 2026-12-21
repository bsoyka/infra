# TLS certificate for contacts.bensoyka.net, for the app's API Gateway custom
# domain (bsoyka/contacts). It is here because proving ownership means writing
# a DNS record in a zone this repo manages. The app's own Terraform only
# attaches the certificate by ARN (outputs.tf).
#
# The hostname's own record (pointing at the API Gateway domain) is in
# ../dns/zones-bensoyka-net.tf, added once the app's first deploy has made it.
resource "aws_acm_certificate" "contacts" {
  domain_name       = local.hostname
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "cloudflare_dns_record" "cert_validation" {
  zone_id = local.bensoyka_net_zone_id
  name    = trimsuffix(tolist(aws_acm_certificate.contacts.domain_validation_options)[0].resource_record_name, ".")
  type    = tolist(aws_acm_certificate.contacts.domain_validation_options)[0].resource_record_type
  content = trimsuffix(tolist(aws_acm_certificate.contacts.domain_validation_options)[0].resource_record_value, ".")
  ttl     = 1
  proxied = false
}

resource "aws_acm_certificate_validation" "contacts" {
  certificate_arn         = aws_acm_certificate.contacts.arn
  validation_record_fqdns = [cloudflare_dns_record.cert_validation.name]
}
