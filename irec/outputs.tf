output "tunnel_id" {
  description = "The irec-live tunnel. Goes in ../dns/zones-bensoyka-net.tf (irec_tunnel_id)."
  value       = cloudflare_zero_trust_tunnel_cloudflared.irec.id
}
