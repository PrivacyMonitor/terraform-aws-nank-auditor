# Cross-account auditor role for a compliance vendor — one account, or a whole AWS
# Organization, in a single apply. See README.md.

data "aws_region" "current" {}

locals {
  # Fixed names, not variables. The vendor derives the role name from the ARN you submit
  # and then assumes that exact name in every member account, while the StackSet template
  # below hard-codes it. A configurable name would let the two disagree and fail AssumeRole
  # in every member account.
  role_name        = "nank-auditor"
  stack_set_region = coalesce(var.stack_set_region, data.aws_region.current.region)
}

data "aws_iam_policy_document" "trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.vendor_account_id}:root"]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.external_id]
    }
  }
}

resource "aws_iam_role" "auditor" {
  name               = local.role_name
  description        = "Cross-account audit role assumed by nank.ai, the compliance vendor"
  assume_role_policy = data.aws_iam_policy_document.trust.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "security_audit" {
  role       = aws_iam_role.auditor.name
  policy_arn = "arn:aws:iam::aws:policy/SecurityAudit"
}

# Read from JSON rather than written as HCL so the granted permissions are reviewable as a
# plain IAM policy document — the same body the console and CloudFormation paths use.
resource "aws_iam_policy" "additional" {
  name        = "NankAdditionalPermissions"
  description = "Extra permissions required by the compliance vendor"
  policy      = file("${path.module}/policies/additional-permissions.json")
  tags        = var.tags
}

resource "aws_iam_role_policy_attachment" "additional" {
  role       = aws_iam_role.auditor.name
  policy_arn = aws_iam_policy.additional.arn
}

# Organization discovery. Only the management account needs it, and organization_enabled
# already means "this is the management account".
resource "aws_iam_policy" "management" {
  count = var.organization_enabled ? 1 : 0

  name        = "NankManagementAccountPermissions"
  description = "Organization discovery permissions for the compliance vendor"
  policy      = file("${path.module}/policies/management-permissions.json")
  tags        = var.tags
}

resource "aws_iam_role_policy_attachment" "management" {
  count = var.organization_enabled ? 1 : 0

  role       = aws_iam_role.auditor.name
  policy_arn = aws_iam_policy.management[0].arn
}

# ---------------------------------------------------------------------------------------
# Member accounts (organization_enabled only)
#
# Terraform has no native cross-account fan-out, so member accounts are reached through a
# service-managed CloudFormation StackSet. The management account is NOT covered by it —
# StackSets structurally cannot target the management account — which is why the role above
# is created directly, in the same apply.
#
# PREREQUISITE — run once, from the management account (an org with all features enabled),
# in the SAME region as local.stack_set_region: the status is reported per region, so
# activating it in us-east-1 does not help a stack set deployed to ca-central-1.
#
#   aws cloudformation describe-organizations-access --region <stack_set_region>  # ENABLED?
#   aws cloudformation activate-organizations-access --region <stack_set_region>  # if not
#
# Activated through CloudFormation rather than `organizations enable-aws-service-access`:
# that is the documented path, and it also creates the management account's
# AWSServiceRoleForCloudFormationStackSetsOrgAdmin service-linked role. It should register
# the Organizations-side trusted service (`member.org.stacksets.cloudformation.amazonaws.com`,
# visible via `organizations list-aws-service-access-for-organization`) on its own — enabling
# that principal by hand is a troubleshooting step, not a second prerequisite, and it is not
# sufficient alone: it does not flip the CloudFormation-side status the StackSet checks.
#
# A service-managed StackSet fails without it. It is deliberately not managed here: the only
# Terraform resource that enables trusted access is `aws_organizations_organization`, which
# would put your entire AWS Organization under Terraform's management — a later destroy or
# drift-correction could disable unrelated org services.
# ---------------------------------------------------------------------------------------

# Only read when targeting the org root. Terraform evaluates both branches of a conditional,
# so without the count guard this is refreshed even for a caller who supplied explicit OU
# IDs — failing at plan time on credentials that lack
# `organizations:DescribeOrganization`/`ListRoots`.
data "aws_organizations_organization" "this" {
  count = var.organization_enabled && length(var.organizational_unit_ids) == 0 ? 1 : 0
}

resource "aws_cloudformation_stack_set" "auditor" {
  count = var.organization_enabled ? 1 : 0

  name        = var.stack_set_name
  description = "Cross-account audit role assumed by the compliance vendor"

  # SERVICE_MANAGED lets CloudFormation create the execution roles in member accounts
  # itself, and is what auto_deployment requires.
  permission_model = "SERVICE_MANAGED"
  capabilities     = ["CAPABILITY_NAMED_IAM"] # the role has a fixed name
  tags             = var.tags

  # Accounts added to the organization later get the role automatically, no further applies.
  auto_deployment {
    enabled                          = true
    retain_stacks_on_account_removal = false
  }

  # Zero failure tolerance: one member account that cannot take the role fails the apply
  # rather than leaving a silently partial rollout that shows up much later as missing
  # evidence. Under the default STRICT_FAILURE_TOLERANCE mode the effective concurrency is
  # min(max_concurrent_count, failure_tolerance_count + 1), so this deploys one account at a
  # time; the 3 only takes effect if the tolerance is ever raised.
  operation_preferences {
    failure_tolerance_count = 0
    max_concurrent_count    = 3
  }

  # The template body ships with placeholder parameter defaults, so the real values are
  # passed here. `ManagementAccountId` is deliberately left at its `""` default: the
  # management account's role is created directly above, and a service-managed StackSet
  # never targets it, so the template's management-only policy must stay suppressed
  # everywhere this body is deployed.
  parameters = {
    ExternalId      = var.external_id
    VendorAccountId = var.vendor_account_id
  }

  template_body = file("${path.module}/auditor-template.yaml")
}

resource "aws_cloudformation_stack_set_instance" "org" {
  count = var.organization_enabled ? 1 : 0

  stack_set_name            = aws_cloudformation_stack_set.auditor[0].name
  stack_set_instance_region = local.stack_set_region

  deployment_targets {
    organizational_unit_ids = length(var.organizational_unit_ids) > 0 ? var.organizational_unit_ids : [data.aws_organizations_organization.this[0].roots[0].id]
  }
}
