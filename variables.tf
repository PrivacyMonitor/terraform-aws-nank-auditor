variable "external_id" {
  type        = string
  sensitive   = true
  description = "Workspace-specific external ID from the vendor's connection flow (GET .../integrations/{id}/setup). Confused-deputy protection — treat it as a secret."
}

variable "vendor_account_id" {
  type        = string
  default     = "905418468961"
  description = "AWS account ID the vendor assumes the role from. Defaults to the vendor's production account — leave it unset unless the setup endpoint returns a different vendorAccountId."

  # Defaulted rather than required: this is the same value for every customer, so making it
  # mandatory only forced everyone to copy a constant. It stays overridable so a caller
  # pointed at a different vendor environment isn't blocked, and the setup endpoint remains
  # the authority — if the vendorAccountId it returns differs from this default, pass it.
  validation {
    condition     = can(regex("^[0-9]{12}$", var.vendor_account_id))
    error_message = "vendor_account_id must be a 12-digit AWS account ID — take it from the setup endpoint's vendorAccountId."
  }
}

variable "organization_enabled" {
  type    = bool
  default = false
  # One flag covers both jobs. Enabling it means "I am applying in the management account of
  # an AWS Organization": it adds the org-discovery policy to this account's role *and*
  # deploys the same role to every member account via a service-managed StackSet. The two
  # always coincide, because a service-managed StackSet can only be created from the
  # management account.
  description = "Apply in an AWS Organization's management account: adds org-discovery permissions and deploys the role to member accounts."
}

variable "organizational_unit_ids" {
  type        = list(string)
  default     = []
  description = "OU IDs to deploy the member-account role to. Empty (the default) targets the organization root, i.e. every account. Ignored unless organization_enabled."
}

variable "stack_set_name" {
  type        = string
  default     = "nank-auditor"
  description = "Name of the StackSet created in the management account. Ignored unless organization_enabled."
}

variable "stack_set_region" {
  type    = string
  default = null
  # IAM is global, so this only decides where the stack records live. Defaults to the
  # caller's provider region.
  #
  # Changing it after the first apply REPLACES every stack-set instance: the region is part
  # of an instance's identity, so the auditor role is deleted and recreated in every member
  # account and sync fails for the duration. Decide it before the first apply.
  description = "Region for the StackSet and the member-account stacks it creates. Defaults to the provider's region."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to the IAM role, the managed policies, and the StackSet."
}
