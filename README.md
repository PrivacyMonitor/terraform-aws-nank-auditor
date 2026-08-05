# terraform-aws-nank-auditor

Creates the cross-account IAM role the compliance vendor assumes to read your AWS
configuration. Everything it grants is read-only.

One module covers both cases: a single AWS account, or every account in an AWS
Organization.

## Before you start

Call the vendor's setup endpoint to get your `externalId` and `vendorAccountId`:

```
GET /organizations/{orgId}/integrations/{id}/setup
```

Treat the external ID as a secret — pass it from a variable or your secret store, don't
commit it.

## One AWS account

```hcl
module "nank_auditor" {
  source  = "PrivacyMonitor/nank-auditor/aws"
  version = "~> 1.0"

  external_id       = var.nank_external_id
  vendor_account_id = "123456789012"
}

output "nank_role_arn" {
  value = module.nank_auditor.role_arn
}
```

`terraform apply`, then submit `role_arn` to the vendor and verify the connection.

## Whole AWS Organization

Run with **management account** credentials. One apply covers the management account's role
*and* every member account.

```hcl
module "nank_auditor" {
  source  = "PrivacyMonitor/nank-auditor/aws"
  version = "~> 1.0"

  external_id       = var.nank_external_id
  vendor_account_id = "123456789012"

  organization_enabled = true

  # Optional — omit to target the organization root, i.e. every account.
  # organizational_unit_ids = ["ou-abcd-11111111"]
}
```

One-time prerequisite, from the management account:

```bash
aws organizations enable-aws-service-access \
  --service-principal stacksets.cloudformation.amazonaws.com
```

Member accounts are reached through a service-managed CloudFormation StackSet, because
Terraform has no native cross-account fan-out. Auto-deployment is on, so accounts added to
the organization later get the role with no further applies.

Submit the **management account's** `role_arn`. Member-account roles are discovered by the
vendor, not submitted.

## Examples

The snippets above are `module` blocks — this module declares no provider of its own, so it
needs a root module around it. `examples/` has that wiring complete, ready to copy or clone:

- [`examples/single-account`](examples/single-account) — one AWS account.
- [`examples/organization`](examples/organization) — management account plus every member
  account, in one apply.

Each is a runnable directory: `cp terraform.tfvars.example terraform.tfvars`, fill in the
two values from the setup endpoint, `terraform init && terraform apply`.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `external_id` | string | *required* | External ID from the setup endpoint. Sensitive. |
| `vendor_account_id` | string | *required* | AWS account ID that assumes the role. |
| `organization_enabled` | bool | `false` | Apply in an Organization's management account: adds org-discovery permissions and deploys to member accounts. |
| `organizational_unit_ids` | list(string) | `[]` | OUs to target. Empty = organization root. |
| `stack_set_name` | string | `"nank-auditor"` | StackSet name in the management account. |
| `stack_set_region` | string | provider's region | Where StackSet records live. IAM is global. |
| `tags` | map(string) | `{}` | Tags for the role, policies, and StackSet. |

## Outputs

| Name | Description |
|---|---|
| `role_arn` | Submit this to the vendor. |
| `role_name` | `nank-auditor`. |
| `stack_set_name` | Null unless `organization_enabled`. |
| `stack_set_id` | Null unless `organization_enabled`. |

## Notes

- **The role name is fixed at `nank-auditor`.** The vendor derives it from the ARN you
  submit and assumes that same name in every member account, and the StackSet template
  hard-codes it. Making it configurable would let the two disagree.
- **`stack_set_region` is decided once.** Changing it after the first apply replaces every
  stack-set instance, deleting and recreating the role in every member account.
- **Changing `external_id` or `vendor_account_id`** updates the trust policy in place; for
  member accounts it flows through a StackSet update.

## License

Apache License 2.0 — see [LICENSE](LICENSE).

Copyright 2026 PrivacyMonitor
