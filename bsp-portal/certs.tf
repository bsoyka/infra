# TLS certificates for the portal's and Studio's hostnames, for CloudFront.
# They are here because proving ownership means writing DNS records in zones
# this repo manages, which a bsp-portal deploy has no access to. A deploy only
# attaches the certificate by ARN (outputs.tf).
#
# The hostnames' own records (pointing at each CloudFront distribution) are
# added to ../dns once the first deploy has made the distributions.
locals {
  hosts = {
    "my-staging.soyka.photos"     = { environment = "staging", zone_id = local.soyka_photos_zone_id }
    "my.soyka.photos"             = { environment = "production", zone_id = local.soyka_photos_zone_id }
    "studio-staging.bensoyka.net" = { environment = "staging", zone_id = local.bensoyka_net_zone_id }
    "studio.bensoyka.net"         = { environment = "production", zone_id = local.bensoyka_net_zone_id }
  }
}

resource "aws_acm_certificate" "host" {
  for_each = local.hosts

  domain_name       = each.key
  validation_method = "DNS"

  tags = {
    Project     = "bsp-portal"
    Environment = each.value.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "cloudflare_dns_record" "cert_validation" {
  for_each = local.hosts

  zone_id = each.value.zone_id
  name    = trimsuffix(tolist(aws_acm_certificate.host[each.key].domain_validation_options)[0].resource_record_name, ".")
  type    = tolist(aws_acm_certificate.host[each.key].domain_validation_options)[0].resource_record_type
  content = trimsuffix(tolist(aws_acm_certificate.host[each.key].domain_validation_options)[0].resource_record_value, ".")
  ttl     = 1
  proxied = false
}

resource "aws_acm_certificate_validation" "host" {
  for_each = local.hosts

  certificate_arn         = aws_acm_certificate.host[each.key].arn
  validation_record_fqdns = [cloudflare_dns_record.cert_validation[each.key].name]
}
