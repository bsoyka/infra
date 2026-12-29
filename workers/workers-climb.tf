# climb: https://github.com/bsoyka/climb
#
# Participant manager for Verticality outings. The hostname is protected by
# Cloudflare Access (access/apps.tf); the Worker also checks the Access JWT
# itself. Its D1 database is created with `wrangler d1 create climb`.

resource "cloudflare_workers_custom_domain" "climb" {
  account_id = local.account_id
  zone_id    = local.zone_ids["bensoyka.net"]
  hostname   = "climb.bensoyka.net"
  service    = "climb"
}
