output "ben_emails" {
  description = "Addresses in the Ben group, from the PGP key."
  value       = local.ben_emails
}

output "upload_aud" {
  description = "Access audience tag for upload.bensoyka.net. Goes in share-upload's wrangler.toml (ACCESS_AUD)."
  value       = cloudflare_zero_trust_access_application.upload.aud
}

output "contacts_aud" {
  description = "Access audience tag for contacts.bensoyka.net. Goes in bsoyka/contacts terraform.tfvars (access_aud)."
  value       = cloudflare_zero_trust_access_application.contacts.aud
}

output "irec_aud" {
  description = "Access audience tag for irec.bensoyka.net. Goes in ansible/inventory/host_vars/irec-live/vars.yml (irec_live_access_aud)."
  value       = cloudflare_zero_trust_access_application.irec.aud
}

output "studio_aud" {
  description = "Access audience tags for Studio, by environment. The Studio function checks the JWT against its own."
  value       = { for env, app in cloudflare_zero_trust_access_application.studio : env => app.aud }
}

output "studio_mcp_aud" {
  description = "Access audience tags for Studio's MCP server, by environment. The MCP function checks the JWT against its own."
  value       = { for env, app in cloudflare_zero_trust_access_application.studio_mcp : env => app.aud }
}

output "climb_aud" {
  description = "Access audience tag for climb.bensoyka.net. Goes in bsoyka/climb wrangler.jsonc (ACCESS_AUD)."
  value       = cloudflare_zero_trust_access_application.climb.aud
}
