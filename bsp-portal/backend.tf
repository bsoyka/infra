terraform {
  backend "s3" {
    bucket       = "bsoyka-tfstate"
    key          = "infra-bsp-portal.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}
