output "role_arns" {
  description = "IRSA role per namespace"
  value       = module.external_secrets.role_arns
}

output "secret_store_names" {
  description = "SecretStore name per namespace, for ExternalSecret manifests"
  value       = module.external_secrets.secret_store_names
}
