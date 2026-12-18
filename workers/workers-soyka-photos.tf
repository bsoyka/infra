# soyka-photos: https://github.com/bsoyka/soykaphotos.com
#
# My photography site, at www.soyka.photos. photos.bensoyka.net is a private test
# address, where the Access catch-all (access/apps.tf) only lets me in.

resource "cloudflare_workers_custom_domain" "soyka_photos" {
  account_id = local.account_id
  zone_id    = local.zone_ids["soyka.photos"]
  hostname   = "www.soyka.photos"
  service    = "soyka-photos"
}

resource "cloudflare_workers_custom_domain" "soyka_photos_preview" {
  account_id = local.account_id
  zone_id    = local.zone_ids["bensoyka.net"]
  hostname   = "photos.bensoyka.net"
  service    = "soyka-photos"
}
