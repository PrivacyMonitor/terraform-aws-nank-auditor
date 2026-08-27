# One AWS account. A complete root module — copy this directory, or paste the blocks below
# into your own configuration. See README.md.

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}

module "nank_auditor" {
  source  = "PrivacyMonitor/nank-auditor/aws"
  version = "~> 1.0"

  external_id = var.external_id

  # vendor_account_id defaults to the vendor's production account. Set it only if the setup
  # endpoint returns a different vendorAccountId.
}
