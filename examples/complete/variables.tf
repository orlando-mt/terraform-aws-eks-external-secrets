variable "region" {
  description = "AWS region"
  type        = string
}

variable "cluster_name" {
  description = "Name of an existing EKS cluster"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster OIDC provider"
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC issuer URL of the cluster"
  type        = string
}

variable "install_operator" {
  description = "Install the operator with Helm"
  type        = bool
  default     = true
}

variable "chart_version" {
  description = "Chart version to install"
  type        = string
  default     = null
}

variable "tenants" {
  description = "Namespaces and the secrets each may read"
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
}

variable "tags" {
  description = "Tags applied to all IAM resources"
  type        = map(string)
  default     = {}
}
