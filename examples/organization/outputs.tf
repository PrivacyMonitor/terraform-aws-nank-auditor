output "role_arn" {
  description = "The MANAGEMENT account's role. This is the only ARN you submit — member-account roles are discovered by the vendor, not submitted."
  value       = module.nank_auditor.role_arn
}

output "stack_set_name" {
  description = "StackSet deploying the role to member accounts. Pass it to `aws cloudformation list-stack-instances --stack-set-name` to check the rollout."
  value       = module.nank_auditor.stack_set_name
}
