# terraform-aws-nank-auditor

Creates the cross-account IAM role that nank.ai, the compliance vendor,
assumes to read your AWS configuration. Everything it grants is read-only.

One module covers both cases: a single AWS account, or every account in an AWS
Organization.

## At a glance

| | Count | Details |
|---|---|---|
| IAM roles created | **1** per account | `nank-auditor`. External ID required to assume it. |
| Policies attached | **2** (**3** in an Organization's management account) | [What the role can read](#what-the-role-can-read) |
| API operations the vendor calls | **26**, all read-only | [What the vendor collects](#what-the-vendor-collects) |
| Resource types collected | **13** | [What the vendor collects](#what-the-vendor-collects) |
| Write actions granted | **0** | |

The role is *granted* more than the vendor *calls*: `SecurityAudit` is AWS's broad read-only
audit policy, so new checks need no change on your side. The table below is what is actually
called today.

## What the vendor collects

Configuration metadata only: never object contents, log contents, database rows or secrets.
Account-scope calls run once per account; region-scope calls run only in the regions you
select in the app (no selection = every region enabled in the account). In an Organization, every call runs in every account you keep in scope in the
app. The app lists every account in the Organization, including any outside
`organizational_unit_ids`: those have no role, so mark them out of scope or their sync fails.

| Resource type | Scope | API operations |
|---|---|---|
| *(connection check)* | Account | `sts:GetCallerIdentity` (needs no permission) |
| *(member account discovery)* | Management account | `organizations:ListAccounts` |
| *(enabled regions)* | Account | `ec2:DescribeRegions` |
| S3 bucket | Account list, per-bucket reads by bucket region | `s3:ListBuckets`, `s3:GetBucketLocation` (only with no region selection), `s3:GetBucketEncryption`, `s3:GetBucketLogging`, `s3:GetBucketVersioning` |
| IAM password policy | Account | `iam:GetAccountPasswordPolicy` |
| IAM account summary (root MFA) | Account | `iam:GetAccountSummary` |
| IAM user (from the credential report: MFA, password and access-key age) | Account | `iam:GenerateCredentialReport`, `iam:GetCredentialReport` |
| EC2 instance | Region | `ec2:DescribeInstances` |
| EBS volume | Region | `ec2:DescribeVolumes` |
| VPC (flow logs) | Region | `ec2:DescribeVpcs`, `ec2:DescribeFlowLogs` |
| RDS DB instance | Region | `rds:DescribeDBInstances` |
| Load balancer (ALB/NLB) | Region | `elasticloadbalancing:DescribeLoadBalancers`, `elasticloadbalancing:DescribeListeners` |
| CloudTrail trail | Region | `cloudtrail:DescribeTrails`, `cloudtrail:GetTrailStatus` |
| EFS file system | Region | `elasticfilesystem:DescribeFileSystems` |
| KMS key (rotation) | Region | `kms:ListKeys`, `kms:DescribeKey`, `kms:GetKeyRotationStatus` |
| Auto Scaling group | Region | `autoscaling:DescribeAutoScalingGroups` |

### What region selection does not limit

Selecting regions keeps every regional call inside them, with these exceptions:

- **Global services** run regardless of selection: `sts:GetCallerIdentity`,
  `organizations:ListAccounts`, and every IAM call.
- **S3**: `s3:ListBuckets` is global and returns every bucket in the account. The vendor reads
  details only for buckets in a selected region, each sent to that bucket's region.
- **`ec2:DescribeRegions`** goes to the first selected region that is enabled by default in every
  account. If you select only opt-in regions, it goes to `us-east-1` instead.
- **CloudTrail**: a trail that covers all regions is collected even if it was created in a region
  you did not select. The vendor reads it from a selected region and never calls the other one.
  A trail that covers only an unselected region is not collected.
  For example, you select only `ca-central-1`. A trail created in `us-east-1` that covers all
  regions is collected, read from `ca-central-1`. A trail that covers only `us-east-1` is not.

Two names differ from the IAM action they need: `s3:ListBuckets` is authorized by
`s3:ListAllMyBuckets`, and `s3:GetBucketEncryption` by `s3:GetEncryptionConfiguration`.

To see every call as it happens, filter CloudTrail on the role:
`userIdentity.sessionContext.sessionIssuer.userName = nank-auditor`.

## How the vendor stores what it collects

| | Today |
|---|---|
| What is kept | The full response of every call above, unredacted, plus each check's result. Auditors need the original response, so nothing is trimmed. This includes IAM user names and their MFA, password and access-key dates (from the credential report), resource tags and descriptions, IP addresses and DNS names, RDS endpoints and master user names, and in an Organization each member account's email. None of the calls above returns passwords, access keys, secret values, object or log contents, or database rows. |
| Where | Azure Database for PostgreSQL in Azure's Canada Central region, inside the vendor's private network, with public network access disabled. |
| Encryption at rest | Azure's built-in storage encryption, with Azure-managed keys. No per-customer key and no field-level encryption yet. |
| Encryption in transit | TLS between AWS and the vendor, and between the vendor's application and its database. |
| Who in your organization can read it | Members of your organization whose role can view monitors, in the app and through its API. |
| How long | Kept until deleted; there is no automatic expiry yet. Disconnecting the integration does not erase it. Database backups are kept 30 days. |
| AI processing | When you run AI verification on a control or requirement, each linked monitor's pass/fail counts and failure reasons are sent to Azure OpenAI in Azure's East US 2 region. The stored responses are not sent. |

**Tags and descriptions are stored as you wrote them.** They are free text, so keep secrets out of them.

## What the role can read

| Policy | What it does |
|---|---|
| `SecurityAudit` | AWS-managed and versioned by AWS, which adds actions over time; the current version and its full action list are in the [AWS Managed Policy Reference](https://docs.aws.amazon.com/aws-managed-policy/latest/reference/SecurityAudit.html). The descriptive reads an auditor needs — IAM, security groups, S3 bucket settings, encryption and backup configuration. |
| `NankAdditionalPermissions` | 3 actions denied; 17 allow entries, 3 of them `identitystore:` wildcards (`Describe*`, `Get*`, `List*`). Denies `rds:DownloadDBLogFilePortion`, `datapipeline:EvaluateExpression` and `datapipeline:QueryObjects` — three `SecurityAudit` grants that read data directly (RDS log files, pipeline objects). Adds read-only CodeCommit pull-request, IAM Identity Center and AWS Backup calls that `SecurityAudit` doesn't cover; none is called today, they are granted so those checks can ship without a redeploy. Two of them reach beyond configuration: the CodeCommit calls return pull-request titles, descriptions and review comments, and the `identitystore:` calls return your workforce users and groups, including names, email addresses, phone numbers and postal addresses. |
| `NankManagementAccountPermissions` | 7 actions allowed. Only when `organization_enabled`, and only in the management account: `organizations:List*` / `Describe*`, to enumerate member accounts. |

### Full action list of the two module policies

Kept in step with [`policies/`](https://github.com/PrivacyMonitor/terraform-aws-nank-auditor/tree/main/policies), which is what Terraform applies.

**`NankAdditionalPermissions`** (every account)

| Effect | Service | Actions |
|---|---|---|
| Deny | RDS | `rds:DownloadDBLogFilePortion` |
| Deny | Data Pipeline | `datapipeline:EvaluateExpression`, `datapipeline:QueryObjects` |
| Allow | AWS Backup | `backup:DescribeBackupVault`, `backup:GetBackupPlan`, `backup:GetBackupSelection`, `backup:ListBackupJobs`, `backup:ListBackupPlans`, `backup:ListBackupSelections`, `backup:ListProtectedResources`, `backup:ListRecoveryPointsByResource` |
| Allow | CodeCommit | `codecommit:GetApprovalRuleTemplate`, `codecommit:ListPullRequests`, `codecommit:GetPullRequest`, `codecommit:GetPullRequestApprovalStates`, `codecommit:GetCommentsForPullRequest` |
| Allow | IAM Identity Center | `identitystore:Describe*`, `identitystore:Get*`, `identitystore:List*`, `identitystore:IsMemberInGroups` |

**`NankManagementAccountPermissions`** (management account only, when `organization_enabled`)

| Effect | Service | Actions |
|---|---|---|
| Allow | Organizations | `organizations:DescribeAccount`, `organizations:DescribeOrganization`, `organizations:ListAccounts`, `organizations:ListAccountsForParent`, `organizations:ListOrganizationalUnitsForParent`, `organizations:ListRoots`, `organizations:ListTagsForResource` |

Nothing here can write or delete, and nothing grants `s3:GetObject`, database queries or
`kms:Decrypt`. The role can still read more than the vendor calls: `SecurityAudit` includes
reads whose responses can contain secrets you keep in configuration, such as EC2 user data
(`ec2:DescribeInstanceAttribute`), ECS task-definition environment variables
(`ecs:DescribeTaskDefinition`), CloudFormation templates (`cloudformation:GetTemplate`) and
CodeBuild project environment variables (`codebuild:BatchGetProjects`). The vendor calls none
of them: the table above is every call, and CloudTrail shows each one. `SecurityAudit` is
AWS-managed, so its statements live with AWS rather than in this repo, and your role always
has AWS's current default version. The two policies this module writes itself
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
| `external_id` | string | *required* | External ID from the app's AWS connection screen. Sensitive. |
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
- **Who assumes the role.** The trust policy names the vendor's AWS account (`905418468961`)
  and requires your external ID. The vendor's application reaches your role through one role
  in that account, `nank-collector`, whose only permission is `sts:AssumeRole` on roles named
  `nank-auditor`. The application gets that role's credentials through workload identity
  federation from Azure and holds no long-lived AWS access keys.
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
