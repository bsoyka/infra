# bensoyka.net: tools that are just for me (and sometimes a few people I let
# in). Public-facing things stay on bensoyka.com. Every hostname here sits
# behind Cloudflare Access -- see access/ -- so nothing new can go live
# unprotected by accident.
#
# The apex (landing page) and upload.bensoyka.net are Workers Custom Domains
# (workers/workers-*.tf), which manage their own DNS. The hand-written records
# (contacts, Studio, IREC Live) are at the bottom of this file.

locals {
  # This zone's slice of the curated zone settings (see locals.tf). A new
  # zone with nothing legacy on it, so the TLS core is as strict as it goes.
  bensoyka_net_settings = {
    "bensoyka.net/always_online"            = { zone = "bensoyka.net", setting_id = "always_online", value = "off" }
    "bensoyka.net/always_use_https"         = { zone = "bensoyka.net", setting_id = "always_use_https", value = "on" }
    "bensoyka.net/automatic_https_rewrites" = { zone = "bensoyka.net", setting_id = "automatic_https_rewrites", value = "on" }
    "bensoyka.net/brotli"                   = { zone = "bensoyka.net", setting_id = "brotli", value = "on" }
    "bensoyka.net/browser_check"            = { zone = "bensoyka.net", setting_id = "browser_check", value = "on" }
    "bensoyka.net/challenge_ttl"            = { zone = "bensoyka.net", setting_id = "challenge_ttl", value = 1800 }
    "bensoyka.net/early_hints"              = { zone = "bensoyka.net", setting_id = "early_hints", value = "off" }
    "bensoyka.net/hotlink_protection"       = { zone = "bensoyka.net", setting_id = "hotlink_protection", value = "off" }
    "bensoyka.net/min_tls_version"          = { zone = "bensoyka.net", setting_id = "min_tls_version", value = "1.2" }
    "bensoyka.net/opportunistic_encryption" = { zone = "bensoyka.net", setting_id = "opportunistic_encryption", value = "on" }
    "bensoyka.net/rocket_loader"            = { zone = "bensoyka.net", setting_id = "rocket_loader", value = "off" }
    "bensoyka.net/security_level"           = { zone = "bensoyka.net", setting_id = "security_level", value = "medium" }
    "bensoyka.net/ssl"                      = { zone = "bensoyka.net", setting_id = "ssl", value = "strict" }
    "bensoyka.net/tls_1_3"                  = { zone = "bensoyka.net", setting_id = "tls_1_3", value = "on" }
  }
}

# HSTS for everything on this zone. Every host here is one of my own tools,
# proxied and HTTPS-only, so subdomains are included.
resource "cloudflare_zone_setting" "bensoyka_net_hsts" {
  zone_id    = local.zone_ids["bensoyka.net"]
  setting_id = "security_header"
  value = {
    strict_transport_security = {
      enabled            = true
      max_age            = 15552000 # 180 days
      include_subdomains = true
      preload            = false
      nosniff            = true
    }
  }
}

# ------------ CONTACTS ------------

# contacts.bensoyka.net: my address book (bsoyka/contacts), an API Gateway
# custom domain. Proxied, because Access only sees requests that pass through
# Cloudflare.
#
# The target is the `dns_target` output of bsoyka/contacts' own Terraform,
# which exists only after that repo's first apply. Until it is filled in, no
# record is made.
locals {
  contacts_api_target = "d-cvz3cx6u51.execute-api.us-east-1.amazonaws.com"
}

resource "cloudflare_dns_record" "bensoyka_net_contacts" {
  count = local.contacts_api_target == "" ? 0 : 1

  zone_id = local.zone_ids["bensoyka.net"]
  name    = "contacts.bensoyka.net"
  type    = "CNAME"
  content = local.contacts_api_target
  ttl     = 1
  proxied = true
}

# ------------ STUDIO ------------

# studio.bensoyka.net and studio-staging.bensoyka.net: Studio for Ben Soyka Photography
# (bsoyka/bsp-portal), a CloudFront distribution per environment. Proxied, because Access only
# sees requests that pass through Cloudflare (applications in ../access/apps.tf).
#
# Each target is the `dns_records` output of bsp-portal's deploy for that environment, which
# exists only after its first deploy. An empty target makes no record.
locals {
  bsp_studio_targets = {
    "studio-staging.bensoyka.net" = "d3t8ufkjwuz4pd.cloudfront.net"
    "studio.bensoyka.net"         = ""
  }
}

resource "cloudflare_dns_record" "bensoyka_net_bsp_studio" {
  for_each = { for host, target in local.bsp_studio_targets : host => target if target != "" }

  zone_id = local.zone_ids["bensoyka.net"]
  name    = each.key
  type    = "CNAME"
  content = each.value
  ttl     = 1
  proxied = true
}

# ------------ IREC LIVE ------------

# irec.bensoyka.net: IREC Live (bsoyka/irec-live), on an EC2 instance with no
# inbound ports, reached through a Cloudflare Tunnel (../irec). Proxied, which
# a tunnel requires and which puts Access in front (../access/apps.tf).
#
# The ID is the `tunnel_id` output of ../irec, which exists only after its
# first apply. Until it is filled in, no record is made.
locals {
  irec_tunnel_id = ""
}

resource "cloudflare_dns_record" "bensoyka_net_irec" {
  count = local.irec_tunnel_id == "" ? 0 : 1

  zone_id = local.zone_ids["bensoyka.net"]
  name    = "irec.bensoyka.net"
  type    = "CNAME"
  content = "${local.irec_tunnel_id}.cfargotunnel.com"
  ttl     = 1
  proxied = true
}
