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

## Get started

Pick the example that matches what you're connecting and follow its README — each is a
runnable root module, complete with provider wiring, ready to copy or clone:

- **[`examples/single-account`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/single-account)** — one AWS account.
- **[`examples/organization`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/organization)** — management account plus every
  member account, in one apply. Don't run the single-account example once per account.

Both walk through getting your external ID from the app, the one-time prerequisites, the
apply, and submitting the role ARN back to the vendor.

The rest of this page is reference: what the role can read, and the module's inputs and
outputs for wiring it into your own root module instead of an example.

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
