output "role_arns" {
  description = "Map of namespace to the IRSA role ARN used by its SecretStore"
  value       = { for ns, r in aws_iam_role.tenant : ns => r.arn }
}

output "role_names" {
  description = "Map of namespace to IRSA role name"
  value       = { for ns, r in aws_iam_role.tenant : ns => r.name }
}

output "policy_arns" {
  description = "Map of namespace to the IAM policy ARN scoping its secret access"
  value       = { for ns, p in aws_iam_policy.tenant : ns => p.arn }
}

output "service_account_names" {
  description = "Map of namespace to the service account used by its SecretStore"
  value       = local.service_accounts
}

output "secret_store_names" {
  description = "Map of namespace to its SecretStore name, for use in ExternalSecret manifests"
  value       = local.secret_store_names
}

output "operator_namespace" {
  description = "Namespace where the operator runs"
  value       = var.operator_namespace
}

output "release_status" {
  description = "Status of the operator Helm release (null when not installed by this module)"
  value       = var.install_operator ? helm_release.this[0].status : null
}

output "chart_version" {
  description = "Chart version installed (null when not installed by this module)"
  value       = var.install_operator ? helm_release.this[0].version : null
}
