# Who may sign addresses for pictures on the portal and Studio. CloudFront
# checks each request for /photos/* against the site's own key group, so the
# portal's key opens nothing on Studio. These have no names or tags in their
# ARNs, so a deploy cannot make them (deploy-policy.tf).
#
# Only the public halves are here, one file each in keys/. The private halves
# are in Parameter Store, put there by hand.

locals {
  photo_keys = {
    for pair in setproduct(keys(local.environments), ["portal", "studio"]) :
    "${pair[0]}-${pair[1]}" => { environment = pair[0], site = pair[1] }
  }
}

resource "aws_cloudfront_public_key" "photos" {
  for_each = local.photo_keys

  # A key can't be changed in place, so a new one is made beside the old one.
  name_prefix = "bsp-portal-${each.key}-photos-"
  comment     = "Signs picture addresses for the ${each.value.environment} ${each.value.site}"
  encoded_key = file("${path.module}/keys/${each.key}.pem")

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_cloudfront_key_group" "photos" {
  for_each = local.photo_keys

  name    = "bsp-portal-${each.key}-photos"
  comment = "Picture addresses on the ${each.value.environment} ${each.value.site}"
  items   = [aws_cloudfront_public_key.photos[each.key].id]
}

output "photo_keys" {
  description = "Per environment and site: the key group its distribution trusts, and the public key's ID, which goes in every signed address. Neither is secret."
  value = {
    for name, k in local.photo_keys : name => {
      key_group_id  = aws_cloudfront_key_group.photos[name].id
      public_key_id = aws_cloudfront_public_key.photos[name].id
    }
  }
}
