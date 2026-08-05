output "role_arn" {
  description = "Submit this ARN in the vendor UI to finish the connection."
  value       = module.nank_auditor.role_arn
}
