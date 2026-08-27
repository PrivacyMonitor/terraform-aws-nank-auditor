# Example: one AWS account

Creates the read-only auditor role in a single AWS account.

## Before you start

Call the vendor's setup endpoint to get your `externalId`:

```
GET /organizations/{orgId}/integrations/{id}/setup
```

That is the only value you need to supply. The account the vendor assumes the role from is
already baked into the module — there is nothing to copy or compare.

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

Submit that ARN in the vendor UI and verify the connection.

## Connecting a whole AWS Organization instead?

Use [`examples/organization`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/examples/organization) — one apply covers the
management account and every
member account. Don't run this example once per account.
