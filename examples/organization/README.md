# Example: whole AWS Organization

One apply covers the management account's role **and** every member account. Do not run the
single-account example once per account.

## Before you start

Get your external ID from the nank.ai app. Go to **Integration → Amazon Web Services →
Connect AWS**, and pick **AWS Organization** on the first step:

![Connect AWS — choose AWS Organization](https://raw.githubusercontent.com/PrivacyMonitor/terraform-aws-nank-auditor/main/images/aws_org_1.png)

The next step shows the **External ID**. Copy it — that is the only value you need to supply:

![Connect AWS — external ID, vendor account ID, role name](https://raw.githubusercontent.com/PrivacyMonitor/terraform-aws-nank-auditor/main/images/aws_org_2.png)

Leave this step open; you come back to it at the end to paste the management account's role
ARN.

The other two values on that screen are already baked into the module and are shown so you
can confirm they match — there is nothing to copy:

| Screen | Module |
| --- | --- |
| Vendor account ID `905418468961` | `vendor_account_id` default |
| Role name `nank-auditor` | the role this module creates |

The screen describes a service-managed StackSet, which is exactly what this example creates
— Terraform here replaces the console flow, it does not run alongside it.

Run everything with **management account** credentials.

**One-time prerequisite**, from the management account — a service-managed StackSet fails
without it. Run it in the same region as `region` in your `terraform.tfvars`: the status is
reported per region. Check first; most established organizations already have it:

```bash
aws cloudformation describe-organizations-access --region <your-region>   # → ENABLED?
aws cloudformation activate-organizations-access --region <your-region>   # only if not
```

Your organization must also have all features enabled — service-managed StackSets are
unavailable with consolidated billing only.

Trusted access is activated through CloudFormation rather than
`aws organizations enable-aws-service-access`: that is the path AWS documents, and it also
creates the `AWSServiceRoleForCloudFormationStackSetsOrgAdmin` service-linked role the
StackSet assumes. `enable-aws-service-access` on its own is not enough — it does not flip
the CloudFormation-side status the StackSet checks.

If the apply still fails on trusted access while `describe-organizations-access` reports
`ENABLED`, check that the Organizations side lists
`member.org.stacksets.cloudformation.amazonaws.com`:

```bash
aws organizations list-aws-service-access-for-organization
```

It is deliberately not managed in Terraform: the only resource that can enable it,
`aws_organizations_organization`, would put your entire organization under Terraform's
management, where a later destroy could disable unrelated org services.

## Run it

```bash
cp terraform.tfvars.example terraform.tfvars   # fill in your external ID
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

That's the **management account's** role — the only ARN you submit. Paste it into **Role ARN
(after the stack finishes)** on the wizard step you left open. Member-account roles are
discovered by the vendor, never submitted individually.

Accounts added to the organization later get the role automatically; no further applies.

To watch the member-account rollout:

```bash
aws cloudformation list-stack-instances \
  --stack-set-name "$(terraform output -raw stack_set_name)" \
  --call-as SELF
```
