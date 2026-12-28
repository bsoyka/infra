# The Cloudflare Tunnel for irec.bensoyka.net (bsoyka/irec-live). The instance
# has no inbound ports: cloudflared on it connects out, and this is the only
# way in. Access sits in front (../access/apps.tf), and the server also checks
# the Access JWT itself.
#
# Managed remotely, so the routing below lives at Cloudflare and the machine
# needs only the tunnel's token.
#
# The hostname's CNAME is in ../dns/zones-bensoyka-net.tf with the zone's other
# records: this repo keeps a directory like this one for what an app needs
# besides its record (contacts/ holds only the certificate), and fills the
# record's target in there.
#
# The token is deliberately not read here. The provider's token data source
# would put it in the state; README.md has the command that sends it straight
# to Parameter Store instead.
resource "cloudflare_zero_trust_tunnel_cloudflared" "irec" {
  account_id = local.account_id
  name       = local.tunnel_name
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "irec" {
  account_id = local.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.irec.id
  source     = "cloudflare"

  config = {
    ingress = [
      { hostname = local.hostname, service = local.origin },
      { service = "http_status:404" },
    ]
  }
}
