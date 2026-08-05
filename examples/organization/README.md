# Example: whole AWS Organization

One apply covers the management account's role **and** every member account. Do not run the
single-account example once per account.

## Before you start

Call the vendor's setup endpoint to get your `externalId` and `vendorAccountId`:

```
GET /organizations/{orgId}/integrations/{id}/setup
```

Run everything with **management account** credentials.

**One-time prerequisite**, from the management account — a service-managed StackSet fails
without it:

```bash
aws organizations enable-aws-service-access \
  --service-principal stacksets.cloudformation.amazonaws.com
```

It is deliberately not managed in Terraform: the only resource that can enable it,
`aws_organizations_organization`, would put your entire organization under Terraform's
management, where a later destroy could disable unrelated org services.

## Run it

```bash
cp terraform.tfvars.example terraform.tfvars   # fill in your values
terraform init
terraform apply
```

`terraform.tfvars` is gitignored — the external ID is a secret. To keep it out of a file
entirely, drop it from the tfvars and export `TF_VAR_external_id` instead.

To target specific OUs instead of the whole organization, uncomment
`organizational_unit_ids` in `main.tf`.

## Then

```bash
terraform output role_arn
```

That's the **management account's** role — the only ARN you submit. Member-account roles are
discovered by the vendor, never submitted individually.

Accounts added to the organization later get the role automatically; no further applies.

To watch the member-account rollout:

```bash
aws cloudformation list-stack-instances \
  --stack-set-name "$(terraform output -raw stack_set_name)" \
  --call-as SELF
```
