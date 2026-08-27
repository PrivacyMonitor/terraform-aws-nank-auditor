# Example: one AWS account

Creates the read-only auditor role in a single AWS account.

## Before you start

Get your external ID from the nank.ai app. Go to **Integration → Amazon Web Services →
Connect AWS**, and pick **AWS account (assume role)** on the first step:

![Connect AWS — choose AWS account (assume role)](https://raw.githubusercontent.com/PrivacyMonitor/terraform-aws-nank-auditor/main/images/aws_account_1.png)

The next step shows the **External ID**. Copy it — that is the only value you need to supply:

![Connect AWS — external ID, vendor account ID, role name](https://raw.githubusercontent.com/PrivacyMonitor/terraform-aws-nank-auditor/main/images/aws_account_2.png)

Leave this step open; you come back to it at the end to paste the role ARN.

The other two values on that screen are already baked into the module and are shown so you
can confirm they match — there is nothing to copy:

| Screen | Module |
| --- | --- |
| Vendor account ID `905418468961` | `vendor_account_id` default |
| Role name `nank-auditor` | the role this module creates |

The screen describes a CloudFormation stack; this example is the Terraform equivalent —
it replaces that console flow, it does not run alongside it.

You need credentials for the account you're connecting, with permission to create IAM roles
and policies.

## Run it

```bash
cp terraform.tfvars.example terraform.tfvars   # fill in your external ID
terraform init
terraform apply
```

`terraform.tfvars` is gitignored — the external ID is a secret. To keep it out of a file
entirely, drop it from the tfvars and export `TF_VAR_external_id` instead.

## Then

```bash
terraform output role_arn
```

Paste that ARN into **Role ARN (after the stack finishes)** on the wizard step you left
open, then continue to verify the connection.

## Connecting a whole AWS Organization instead?

Use [`examples/organization`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/organization) — one apply covers the
management account and every
member account. Don't run this example once per account.
