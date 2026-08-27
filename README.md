# terraform-aws-nank-auditor

Creates the cross-account IAM role the compliance vendor assumes to read your AWS
configuration. Everything it grants is read-only.

One module covers both cases: a single AWS account, or every account in an AWS
Organization.

## What the role can read

| Policy | What it does |
|---|---|
| `SecurityAudit` | AWS-managed. The descriptive reads an auditor needs — IAM, security groups, S3 bucket settings, encryption and backup configuration. |
| `NankAdditionalPermissions` | Denies `rds:DownloadDBLogFilePortion`, `datapipeline:EvaluateExpression` and `datapipeline:QueryObjects` — the three `SecurityAudit` grants that can reach data rather than configuration. Adds read-only CodeCommit pull-request, IAM Identity Center and AWS Backup calls that `SecurityAudit` doesn't cover. |
| `NankManagementAccountPermissions` | Only when `organization_enabled`, and only in the management account: `organizations:List*` / `Describe*`, to enumerate member accounts. |

Nothing here can write, delete, or read object data — no `s3:GetObject`, no database
queries, no `kms:Decrypt`. `SecurityAudit` is AWS-managed, so its statements live with AWS
rather than in this repo; the three grants in it that *can* reach data are the three the
`Deny` above revokes, and a `Deny` always wins. The two policies this module writes itself
are readable in full at [`policies/`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/policies).

## Before you start

Call the vendor's setup endpoint to get your `externalId` — the one value that is specific
to your workspace:

```
GET /organizations/{orgId}/integrations/{id}/setup
```

Treat it as a secret — pass it from a variable or your secret store, don't commit it.

That is the only value you supply. Everything else the role needs — the vendor account it
trusts, the role name, the policies — is already baked into the module.

## One AWS account

```hcl
module "nank_auditor" {
  source  = "PrivacyMonitor/nank-auditor/aws"
  version = "~> 1.0"

  external_id = var.nank_external_id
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

  external_id = var.nank_external_id

  organization_enabled = true

  # Optional — omit to target the organization root, i.e. every account.
  # organizational_unit_ids = ["ou-abcd-11111111"]
}
```

One-time prerequisite, from the management account — trusted access between StackSets and
AWS Organizations. Run these in the **same region you are applying in** (`stack_set_region`,
or your provider's region): the status is reported per region, so activating it elsewhere
does not count. Check whether you already have it (Control Tower and most established
organizations do):

```bash
aws cloudformation describe-organizations-access --region <your-region>
```

If that prints anything other than `ENABLED`:

```bash
aws cloudformation activate-organizations-access --region <your-region>
```

Your organization must also have [all features](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_org_support-all-features.html)
enabled — service-managed StackSets are unavailable with consolidated billing only.

If the apply still fails on trusted access after `describe-organizations-access` reports
`ENABLED`, confirm the Organizations side agrees — the list should contain
`member.org.stacksets.cloudformation.amazonaws.com`:

```bash
aws organizations list-aws-service-access-for-organization
```

Member accounts are reached through a service-managed CloudFormation StackSet, because
Terraform has no native cross-account fan-out. Auto-deployment is on, so accounts added to
the organization later get the role with no further applies.

Submit the **management account's** `role_arn`. Member-account roles are discovered by the
vendor, not submitted.

## Examples

The snippets above are `module` blocks — this module declares no provider of its own, so it
needs a root module around it. `examples/` has that wiring complete, ready to copy or clone:

- [`examples/single-account`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/single-account) — one AWS account.
- [`examples/organization`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/organization) — management account plus
  every member account, in one apply.

Each is a runnable directory: `cp terraform.tfvars.example terraform.tfvars`, fill in your
external ID, `terraform init && terraform apply`.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `external_id` | string | *required* | External ID from the setup endpoint. Sensitive. |
| `vendor_account_id` | string | `"905418468961"` | The vendor's AWS account, already set. Identical for every customer; nothing to supply. |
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
- **Changing `external_id`** updates the trust policy in place; for member accounts it
  flows through a StackSet update.
- **[`auditor-template.yaml`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/blob/main/auditor-template.yaml) is the StackSet body**,
  not something you deploy by hand. Terraform passes the real `ExternalId` and
  `VendorAccountId` into it, which is why its parameter defaults are `REPLACE_WITH_*`
  placeholders. It is the same template the vendor's console flow serves to customers who
  connect with CloudFormation instead of Terraform — kept in one file so both paths grant
  exactly the same permissions.

## License

Apache License 2.0 — see [LICENSE](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/blob/main/LICENSE).

Copyright 2026 PrivacyMonitor
