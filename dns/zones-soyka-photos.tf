# soyka.photos: DNS records, zone settings, and redirects.

locals {
  # This zone's slice of the curated zone settings (see locals.tf).
  soyka_photos_settings = {
    "soyka.photos/always_online"            = { zone = "soyka.photos", setting_id = "always_online", value = "off" }
    "soyka.photos/always_use_https"         = { zone = "soyka.photos", setting_id = "always_use_https", value = "on" }
    "soyka.photos/automatic_https_rewrites" = { zone = "soyka.photos", setting_id = "automatic_https_rewrites", value = "on" }
    "soyka.photos/brotli"                   = { zone = "soyka.photos", setting_id = "brotli", value = "on" }
    "soyka.photos/browser_check"            = { zone = "soyka.photos", setting_id = "browser_check", value = "on" }
    "soyka.photos/challenge_ttl"            = { zone = "soyka.photos", setting_id = "challenge_ttl", value = 1800 }
    "soyka.photos/early_hints"              = { zone = "soyka.photos", setting_id = "early_hints", value = "off" }
    "soyka.photos/hotlink_protection"       = { zone = "soyka.photos", setting_id = "hotlink_protection", value = "off" }
    "soyka.photos/min_tls_version"          = { zone = "soyka.photos", setting_id = "min_tls_version", value = "1.2" }
    "soyka.photos/opportunistic_encryption" = { zone = "soyka.photos", setting_id = "opportunistic_encryption", value = "on" }
    "soyka.photos/rocket_loader"            = { zone = "soyka.photos", setting_id = "rocket_loader", value = "off" }
    "soyka.photos/security_level"           = { zone = "soyka.photos", setting_id = "security_level", value = "medium" }
    "soyka.photos/ssl"                      = { zone = "soyka.photos", setting_id = "ssl", value = "strict" }
    "soyka.photos/tls_1_3"                  = { zone = "soyka.photos", setting_id = "tls_1_3", value = "on" }
  }
}

# soyka.photos redirects to www.soyka.photos (see the redirect ruleset below).
# It points at a proxied placeholder because dynamic redirects only run on
# proxied traffic; the address itself is never reached.
#
# To go back to Pixieset, revert the launch commit: its dashboard asks for
# DNS-only A records to 104.16.185.173 and 104.16.186.173 here.
resource "cloudflare_dns_record" "soyka_photos_apex_a" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "soyka.photos"
  type    = "A"
  content = "192.0.2.1"
  ttl     = 1
  proxied = true
}

# Photography mail, at Fastmail. To go back to iCloud, use mx01.mail.icloud.com
# and mx02.mail.icloud.com, both at priority 10.
resource "cloudflare_dns_record" "soyka_photos_apex_mx" {
  for_each = {
    "us1-smtp.messagingengine.com" = 10
    "us2-smtp.messagingengine.com" = 20
  }

  zone_id  = local.zone_ids["soyka.photos"]
  name     = "soyka.photos"
  type     = "MX"
  content  = each.key
  priority = each.value
  ttl      = 1
  proxied  = false
}

resource "cloudflare_dns_record" "soyka_photos_apex_txt" {
  for_each = toset(["\"apple-domain=om9s8FplMGIE4jKs\"", "google-site-verification=nONQnbI9XM2lkVwYx1a1D4ZII8ZjYxUXsN8Lu88WlcI"])

  zone_id = local.zone_ids["soyka.photos"]
  name    = "soyka.photos"
  type    = "TXT"
  content = each.key
  ttl     = 1
  proxied = false
}

resource "cloudflare_dns_record" "soyka_photos_chat_a" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "chat.soyka.photos"
  type    = "A"
  content = "192.0.2.1"
  ttl     = 1
  proxied = true
}

# Client galleries, still at Pixieset. Must stay DNS-only so Cloudflare for SaaS
# can follow the CNAME and route the hostname to Pixieset, and so Pixieset can
# issue the certificate for it.
#
# Do NOT add a CAA record to this zone: it would block the Let's Encrypt
# issuance this certificate depends on.
resource "cloudflare_dns_record" "soyka_photos_gallery_cname" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "gallery.soyka.photos"
  type    = "CNAME"
  content = "domain.pixieset.com"
  ttl     = 1
  proxied = false
}

# www.soyka.photos is the photography site, a Worker. Its record is made by the
# custom domain in workers/workers-soyka-photos.tf, so there isn't one here.

# Billing emails via Stripe

resource "cloudflare_dns_record" "soyka_photos_billing_txt" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "billing.soyka.photos"
  type    = "TXT"
  content = "stripe-verification=e60b9386772407e02c0729f3632f18b4de4c5868ef9e5ba428fa62c6ba8f2d89"
  ttl     = 1
  proxied = false
}

resource "cloudflare_dns_record" "soyka_photos_bounce_billing_cname" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "bounce.billing.soyka.photos"
  type    = "CNAME"
  content = "custom-email-domain.stripe.com"
  ttl     = 1
  proxied = false
}

# The website's contact form, sent with Cloudflare Email Sending. These only take
# bounces, so mail to soyka.photos still goes to Fastmail. SPF and DKIM are in
# email-auth.tf.
resource "cloudflare_dns_record" "soyka_photos_cf_bounce_mx" {
  for_each = {
    "route1.mx.cloudflare.net" = 35
    "route2.mx.cloudflare.net" = 78
    "route3.mx.cloudflare.net" = 79
  }

  zone_id  = local.zone_ids["soyka.photos"]
  name     = "cf-bounce.soyka.photos"
  type     = "MX"
  content  = each.key
  priority = each.value
  ttl      = 1
  proxied  = false
}

# Where clients' replies to Studio go: Amazon SES receives them for the client
# portal (bsoyka/bsp-portal), one name for each environment. Mail to
# soyka.photos itself still goes to Fastmail, above.
resource "cloudflare_dns_record" "soyka_photos_reply_mx" {
  for_each = toset(["reply-staging.mail.soyka.photos", "reply.mail.soyka.photos"])

  zone_id  = local.zone_ids["soyka.photos"]
  name     = each.key
  type     = "MX"
  content  = "inbound-smtp.us-east-1.amazonaws.com"
  priority = 10
  ttl      = 1
  proxied  = false
}

# Photography newsletters, sent with EmailOctopus: bounces, links, and proof that
# I own the domain. DKIM is in email-auth.tf.
resource "cloudflare_dns_record" "soyka_photos_emailoctopus_cname" {
  for_each = toset(["eom", "eot", "120999478"])

  zone_id = local.zone_ids["soyka.photos"]
  name    = "${each.key}.soyka.photos"
  type    = "CNAME"
  content = "${each.key}.fc46d784e9.balboai.eoidentity.com"
  ttl     = 1
  proxied = false
}

# The client portal (bsoyka/bsp-portal) sends from mail.soyka.photos through
# Amazon SES. This is the bounce (MAIL FROM) host's mail route; its SPF and the
# subdomain's DMARC are in email-auth.tf, and its DKIM records are made in
# ../bsp-portal, next to the SES identity that issues them.
resource "cloudflare_dns_record" "soyka_photos_bounce_mail_mx" {
  zone_id  = local.zone_ids["soyka.photos"]
  name     = "bounce.mail.soyka.photos"
  type     = "MX"
  content  = "feedback-smtp.us-east-1.amazonses.com"
  priority = 10
  ttl      = 1
  proxied  = false
}

# The same for its newsletters, sent from news.soyka.photos.
resource "cloudflare_dns_record" "soyka_photos_bounce_news_mx" {
  zone_id  = local.zone_ids["soyka.photos"]
  name     = "bounce.news.soyka.photos"
  type     = "MX"
  content  = "feedback-smtp.us-east-1.amazonses.com"
  priority = 10
  ttl      = 1
  proxied  = false
}

# HSTS for the proxied hosts on this zone (the apex redirect and www). It does
# not reach DNS-only hosts: the portal sets its own header at CloudFront.
#
# include_subdomains stays off for now. Sent from the apex it would cover every
# subdomain, including gallery.soyka.photos (Pixieset) and the EmailOctopus
# link hosts (eom, eot), so each of those has to be checked over HTTPS first.
resource "cloudflare_zone_setting" "soyka_photos_hsts" {
  zone_id    = local.zone_ids["soyka.photos"]
  setting_id = "security_header"
  value = {
    strict_transport_security = {
      enabled            = true
      max_age            = 15552000 # 180 days
      include_subdomains = false
      preload            = false
      nosniff            = true
    }
  }
}

# Redirects

resource "cloudflare_ruleset" "soyka_photos_redirects" {
  zone_id = local.zone_ids["soyka.photos"]
  name    = "default"
  kind    = "zone"
  phase   = "http_request_dynamic_redirect"

  rules = [
    {
      ref         = "apex_to_www"
      description = "soyka.photos/* -> www.soyka.photos/*"
      expression  = "(http.host eq \"soyka.photos\")"
      action      = "redirect"
      enabled     = true
      action_parameters = {
        from_value = {
          status_code           = 301
          preserve_query_string = true
          target_url = {
            expression = "concat(\"https://www.soyka.photos\", http.request.uri.path)"
          }
        }
      }
    },
    {
      ref         = "28620cea81844b0c883caadb991527de"
      description = "Consultation subdomain"
      expression  = "(http.host eq \"chat.soyka.photos\")"
      action      = "redirect"
      enabled     = true
      action_parameters = {
        from_value = {
          status_code           = 301
          preserve_query_string = true
          target_url = {
            value = "https://cal.com/bsoyka/photography"
          }
        }
      }
    },
  ]
}

# ------------ CLIENT PORTAL ------------

# my.soyka.photos and my-staging.soyka.photos: the client portal (bsoyka/bsp-portal), a
# CloudFront distribution per environment. DNS-only, as ../bsp-portal/README.md says: Stripe's
# webhooks and Apple's domain check must reach it directly, and CloudFront sets its own HSTS and
# security headers.
#
# Each target is the `dns_records` output of bsp-portal's deploy for that environment, which
# exists only after its first deploy. An empty target makes no record.
locals {
  bsp_portal_targets = {
    "my-staging.soyka.photos" = "d1tmnvy74lzfb1.cloudfront.net"
    "my.soyka.photos"         = ""
  }
}

resource "cloudflare_dns_record" "soyka_photos_bsp_portal" {
  for_each = { for host, target in local.bsp_portal_targets : host => target if target != "" }

  zone_id = local.zone_ids["soyka.photos"]
  name    = each.key
  type    = "CNAME"
  content = each.value
  ttl     = 1
  proxied = false
}
