# Changelog

## [1.0.0] - 2026-08-14

### Added
- Initial release: External Secrets Operator installed with Helm plus
  per-namespace tenant configuration
- One IRSA role per namespace, trusted only by that namespace's service
  account, with a policy scoped to the ARNs the tenant declares
- Namespaced SecretStore per tenant; ClusterSecretStore is intentionally
  not supported
- Support for Secrets Manager and Parameter Store, with optional KMS
  decrypt permissions for customer managed keys
- Validations rejecting wildcard-only access and empty policies
