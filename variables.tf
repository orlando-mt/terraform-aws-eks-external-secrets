variable "cluster_name" {
  description = "Name of the EKS cluster (used to derive IAM resource names)"
  type        = string
}

# --- IRSA ------------------------------------------------------------------

variable "oidc_provider_arn" {
  description = "ARN of the cluster's IAM OIDC provider"
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC issuer URL of the cluster (with or without the https:// prefix)"
  type        = string
}

# --- Tenants ---------------------------------------------------------------

variable "tenants" {
  description = <<-EOT
    Map of namespaces to their External Secrets configuration. The map key is
    the Kubernetes namespace. Each entry supports:
      - secret_arns (optional): Secrets Manager ARNs the namespace may read.
        Use prefixes to allow a whole path, e.g.
        "arn:aws:secretsmanager:us-east-1:123456789012:secret:team-a/*".
      - parameter_arns (optional): SSM Parameter Store ARNs it may read.
      - kms_key_arns (optional): customer managed keys needed to decrypt them.
      - provider_service (optional, SecretsManager): SecretsManager or ParameterStore.
      - region (optional): region of the secrets; defaults to the current region.
      - create_service_account (optional, true): create the annotated service account.
      - service_account_name (optional): defaults to <namespace>-external-secrets.
      - create_secret_store (optional, true): create the namespaced SecretStore.
      - secret_store_name (optional, "aws-secrets"): name of the SecretStore.
      - role_name / policy_name (optional): override the derived IAM names.
      - tags (optional): extra tags for the tenant's IAM resources.

    At least one of secret_arns or parameter_arns must be set, so no tenant
    ends up with an empty policy.
  EOT
  type = map(object({
    secret_arns            = optional(list(string), [])
    parameter_arns         = optional(list(string), [])
    kms_key_arns           = optional(list(string), [])
    provider_service       = optional(string, "SecretsManager")
    region                 = optional(string)
    create_service_account = optional(bool, true)
    service_account_name   = optional(string)
    create_secret_store    = optional(bool, true)
    secret_store_name      = optional(string)
    role_name              = optional(string)
    policy_name            = optional(string)
    tags                   = optional(map(string), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for t in var.tenants : length(t.secret_arns) > 0 || length(t.parameter_arns) > 0
    ])
    error_message = "Each tenant must declare at least one secret_arns or parameter_arns entry."
  }

  validation {
    condition = alltrue([
      for t in var.tenants : contains(["SecretsManager", "ParameterStore"], t.provider_service)
    ])
    error_message = "provider_service must be SecretsManager or ParameterStore."
  }

  validation {
    condition = alltrue(flatten([
      for t in var.tenants : [
        for arn in concat(t.secret_arns, t.parameter_arns, t.kms_key_arns) : startswith(arn, "arn:")
      ]
    ]))
    error_message = "secret_arns, parameter_arns and kms_key_arns must be full ARNs."
  }

  validation {
    condition = alltrue([
      for t in var.tenants : !contains(t.secret_arns, "*") && !contains(t.parameter_arns, "*")
    ])
    error_message = "Wildcard-only access is not allowed; scope the ARNs to the tenant's own secrets."
  }

  validation {
    condition = alltrue([
      for t in var.tenants : t.create_secret_store == false || t.create_service_account == true || t.service_account_name != null
    ])
    error_message = "When create_service_account is false, set service_account_name to the existing account referenced by the SecretStore."
  }
}

# --- Operator --------------------------------------------------------------

variable "install_operator" {
  description = "Install the External Secrets Operator with Helm. Set false when it is already installed in the cluster"
  type        = bool
  default     = true
}

variable "release_name" {
  description = "Name of the Helm release"
  type        = string
  default     = "external-secrets"
}

variable "chart_version" {
  description = "Version of the external-secrets chart. Pin it for reproducible rollouts"
  type        = string
  default     = null
}

variable "operator_namespace" {
  description = "Namespace where the operator runs"
  type        = string
  default     = "external-secrets"
}

variable "create_operator_namespace" {
  description = "Create the operator namespace"
  type        = bool
  default     = true
}

variable "install_crds" {
  description = "Install the External Secrets CRDs with the chart"
  type        = bool
  default     = true
}

variable "replica_count" {
  description = "Number of operator replicas"
  type        = number
  default     = 2
}

variable "timeout" {
  description = "Helm release timeout in seconds"
  type        = number
  default     = 600
}

variable "helm_values" {
  description = "Additional Helm values as a flat map of key to value"
  type        = map(string)
  default     = {}
}

# --- Tags ------------------------------------------------------------------

variable "tags" {
  description = "Tags applied to all IAM resources"
  type        = map(string)
  default     = {}
}
