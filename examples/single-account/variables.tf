variable "region" {
  type        = string
  description = "Region the AWS provider talks to. IAM is global, so this only decides where the API calls go — the role is not scoped to it."
}

variable "external_id" {
  type        = string
  sensitive   = true
  description = "Workspace-specific external ID from the vendor's connection flow (GET /organizations/{orgId}/integrations/{id}/setup). Confused-deputy protection — treat it as a secret and keep it out of version control."
}

variable "vendor_account_id" {
  type        = string
  description = "AWS account ID the vendor assumes the role from. Returned by the same setup endpoint as vendorAccountId."
}
