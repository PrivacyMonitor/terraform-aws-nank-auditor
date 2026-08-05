output "role_arn" {
  description = "Paste this ARN into the vendor UI. For an organization this is the management account's role — member-account roles are never submitted directly."
  value       = aws_iam_role.auditor.arn
}

output "role_name" {
  description = "The auditor role name the vendor assumes in every account."
  value       = aws_iam_role.auditor.name
}

output "stack_set_name" {
  description = "StackSet deploying the role to member accounts, for `aws cloudformation list-stack-instances`. Null unless organization_enabled."
  value       = one(aws_cloudformation_stack_set.auditor[*].name)
}

output "stack_set_id" {
  description = "StackSet ID. Null unless organization_enabled."
  value       = one(aws_cloudformation_stack_set.auditor[*].stack_set_id)
}
