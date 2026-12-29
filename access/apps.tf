# Catch-all: every subdomain of bensoyka.net is mine-only unless a more
# specific application below says otherwise. Access matches the most
# specific application for a hostname, so a new tool on this domain is
# protected the moment it gets DNS, with nothing else to remember.
resource "cloudflare_zero_trust_access_application" "bensoyka_net" {
  account_id       = local.account_id
  name             = "bensoyka.net (catch-all)"
  type             = "self_hosted"
  session_duration = local.session_duration

  destinations = [
    { type = "public", uri = "*.bensoyka.net" },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 },
  ]

  app_launcher_visible = false
}

# upload.bensoyka.net: the share-upload Worker (bsoyka/share-upload). Me in a
# browser, the CLI by service token, and any guests.
resource "cloudflare_zero_trust_access_application" "upload" {
  account_id       = local.account_id
  name             = "Upload (share.bensoyka.com)"
  type             = "self_hosted"
  session_duration = local.session_duration

  destinations = [
    { type = "public", uri = "upload.bensoyka.net" },
  ]

  policies = concat(
    [
      { id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 },
      { id = cloudflare_zero_trust_access_policy.service_tokens.id, precedence = 2 },
    ],
    [for p in cloudflare_zero_trust_access_policy.upload_guests : { id = p.id, precedence = 3 }],
  )

  app_launcher_visible = true
}

# contacts.bensoyka.net: my address book (bsoyka/contacts). Me in a browser,
# and later a Mac helper by service token. Other people's phone numbers live
# behind it, so it gets a stricter cookie than the catch-all. The function also
# checks the JWT's audience tag (outputs.tf), that the address is mine, and
# which service token it got.
resource "cloudflare_zero_trust_access_application" "contacts" {
  account_id       = local.account_id
  name             = "Contacts"
  type             = "self_hosted"
  session_duration = local.session_duration

  destinations = [
    { type = "public", uri = "contacts.bensoyka.net" },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 },
    { id = cloudflare_zero_trust_access_policy.service_tokens.id, precedence = 2 },
  ]

  same_site_cookie_attribute = "strict"
  http_only_cookie_attribute = true
  app_launcher_visible       = true
}

# irec.bensoyka.net: IREC Live (bsoyka/irec-live), my tool for running IREC
# meetings. It holds other people's attendance and can write to the team's
# sheet, so only me, no service tokens, and a stricter cookie than the
# catch-all. The server also checks the JWT's audience tag (outputs.tf) and
# that the address is mine.
resource "cloudflare_zero_trust_access_application" "irec" {
  account_id       = local.account_id
  name             = "IREC Live"
  type             = "self_hosted"
  session_duration = local.session_duration

  destinations = [
    { type = "public", uri = "irec.bensoyka.net" },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 },
  ]

  same_site_cookie_attribute = "strict"
  http_only_cookie_attribute = true
  app_launcher_visible       = true
}

# The apex is the one public page: a landing page saying what the domain is
# for and linking to bensoyka.com (workers/workers-bensoyka-net.tf). Bypass
# means no login and no Access JWT.
resource "cloudflare_zero_trust_access_application" "bensoyka_net_apex" {
  account_id = local.account_id
  name       = "bensoyka.net landing page (public)"
  type       = "self_hosted"

  destinations = [
    { type = "public", uri = "bensoyka.net" },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.everyone_bypass.id, precedence = 1 },
  ]

  app_launcher_visible = false
}

# Studio for Ben Soyka Photography (bsoyka/bsp-portal): my side of the client
# portal. It handles money and signed contracts, so each environment gets its
# own application with a short session and a stricter cookie than the
# catch-all. The API also checks the JWT's audience tag (outputs.tf) and that
# the address is mine.
resource "cloudflare_zero_trust_access_application" "studio" {
  for_each = local.studio_hosts

  account_id       = local.account_id
  name             = "Studio (${each.key})"
  type             = "self_hosted"
  session_duration = local.studio_session_duration

  destinations = [
    { type = "public", uri = each.value },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 },
  ]

  same_site_cookie_attribute = "lax"
  http_only_cookie_attribute = true
  app_launcher_visible       = each.key == "production"
}

# Studio's MCP server, at /mcp on the same hosts. A path is more specific than
# its host, so these win over the applications above for that path only.
# Machine clients only: no login page. Access lets any valid service token
# through, so the MCP function also checks the token's client ID against its
# own allowlist, as share-upload does.
resource "cloudflare_zero_trust_access_application" "studio_mcp" {
  for_each = local.studio_hosts

  account_id       = local.account_id
  name             = "Studio MCP (${each.key})"
  type             = "self_hosted"
  session_duration = local.studio_session_duration

  destinations = [
    { type = "public", uri = "${each.value}/mcp" },
  ]

  policies = [
    { id = cloudflare_zero_trust_access_policy.service_tokens.id, precedence = 1 },
  ]

  http_only_cookie_attribute = true
  app_launcher_visible       = false
}

# climb.bensoyka.net: participant manager for Verticality outings
# (bsoyka/climb). It holds students' dates of birth, phone numbers and
# emergency contacts, so it gets its own application and no service tokens.
# The cookie is "lax", not "strict": it is opened on a phone from links and the
# home screen, and a strict cookie is not sent on those arrivals, which loops
# the sign-in redirect on iOS. The Worker checks the Origin of every write.
# Me, plus any officers in local.climb_guests. The Worker also
# checks the JWT's audience tag (outputs.tf) and its own list of addresses.
resource "cloudflare_zero_trust_access_application" "climb" {
  account_id       = local.account_id
  name             = "Climb"
  type             = "self_hosted"
  session_duration = local.session_duration

  destinations = [
    { type = "public", uri = "climb.bensoyka.net" },
  ]

  policies = concat(
    [{ id = cloudflare_zero_trust_access_policy.ben.id, precedence = 1 }],
    [for p in cloudflare_zero_trust_access_policy.climb_guests : { id = p.id, precedence = 2 }],
  )

  same_site_cookie_attribute = "lax"
  http_only_cookie_attribute = true
  app_launcher_visible       = true
}
