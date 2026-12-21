# Credentials come from the usual AWS environment (the same ones used for the
# state bucket). us-east-1, where the contacts app's API Gateway domain lives.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = "contacts-foundation"
      ManagedBy = "bsoyka/infra"
    }
  }
}

# Credentials come from the CLOUDFLARE_API_TOKEN environment variable. Only the
# certificate's validation record is made here; see dns/README.md for the token.
provider "cloudflare" {}
