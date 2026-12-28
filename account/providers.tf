# Credentials come from the usual AWS environment (the same ones used for the
# state bucket). us-east-1 is the trail's home region; the trail itself records
# every region.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = "account"
      ManagedBy = "bsoyka/infra"
    }
  }
}
