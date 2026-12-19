# The portal's sending identity: mail.soyka.photos, signed with its own DKIM
# keys and bounced through its own MAIL FROM host, so its reputation is
# separate from everyday mail on soyka.photos.
#
# It is here, not in bsoyka/bsp-portal, because it is one identity for both
# environments and its records live in a zone this repo manages. The
# environments' configuration sets and templates are made by their deploys.
resource "aws_sesv2_email_identity" "portal" {
  email_identity = local.mail_domain

  dkim_signing_attributes {
    next_signing_key_length = "RSA_2048_BIT"
  }
}

resource "aws_sesv2_email_identity_mail_from_attributes" "portal" {
  email_identity         = aws_sesv2_email_identity.portal.email_identity
  mail_from_domain       = local.mail_from_domain
  behavior_on_mx_failure = "REJECT_MESSAGE"
}

# SES issues three DKIM selectors with the identity. They are only known after
# it exists, so these records are made here; the rest of the subdomain's mail
# records (MX, SPF, DMARC) are static and live in ../dns.
resource "cloudflare_dns_record" "portal_dkim" {
  count = 3

  zone_id = local.soyka_photos_zone_id
  name    = "${aws_sesv2_email_identity.portal.dkim_signing_attributes[0].tokens[count.index]}._domainkey.${local.mail_domain}"
  type    = "CNAME"
  content = "${aws_sesv2_email_identity.portal.dkim_signing_attributes[0].tokens[count.index]}.dkim.amazonses.com"
  ttl     = 1
  proxied = false
}
