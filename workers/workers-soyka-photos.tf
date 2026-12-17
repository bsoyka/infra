# soyka-photos: https://github.com/bsoyka/soykaphotos.com
#
# My photography site. Until it replaces Pixieset on www.soyka.photos, it's only at
# photos.bensoyka.net, where the Access catch-all (access/apps.tf) only lets me in.

resource "cloudflare_workers_custom_domain" "soyka_photos_preview" {
  account_id = local.account_id
  zone_id    = local.zone_ids["bensoyka.net"]
  hostname   = "photos.bensoyka.net"
  service    = "soyka-photos"
}
