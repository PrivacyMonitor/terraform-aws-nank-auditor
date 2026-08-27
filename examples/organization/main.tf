# A whole AWS Organization, in one apply: the management account's role directly, and every
# member account through a service-managed CloudFormation StackSet.
#
# Run this with MANAGEMENT ACCOUNT credentials. See README.md for the one-time
# activate-organizations-access prerequisite.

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

  organization_enabled = true

  # Optional — omit to target the organization root, i.e. every account.
  # organizational_unit_ids = ["ou-abcd-11111111"]
}
