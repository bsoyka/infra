# Credentials come from the usual AWS environment (the same ones used for the
# state bucket). us-east-1, like share/, because CloudFront only accepts ACM
# certificates from that region and the portal's stack lives beside them.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = "bsp-portal-foundation"
      ManagedBy = "bsoyka/infra"
    }
  }
}

# Credentials come from the CLOUDFLARE_API_TOKEN environment variable. Only the
# SES DKIM records are made here (ses.tf); see dns/README.md for the token.
provider "cloudflare" {}
