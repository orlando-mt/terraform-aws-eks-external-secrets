region       = "us-east-1"
cluster_name = "example-cluster"

# Take these from the EKS module outputs oidc_provider_arn / oidc_provider_url
oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"
oidc_provider_url = "oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE"

install_operator = true
chart_version    = "0.10.5"

# One SecretStore per namespace. Each tenant can only read its own prefix,
# enforced by IAM rather than by convention.
tenants = {
  team-a = {
    secret_arns = [
      "arn:aws:secretsmanager:us-east-1:123456789012:secret:team-a/*"
    ]
    kms_key_arns = [
      "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000000"
    ]
  }

  team-b = {
    # Reads the credentials RDS manages in Secrets Manager, plus its own path
    secret_arns = [
      "arn:aws:secretsmanager:us-east-1:123456789012:secret:team-b/*",
      "arn:aws:secretsmanager:us-east-1:123456789012:secret:rds!cluster-*"
    ]
  }

  # Parameter Store instead of Secrets Manager
  platform = {
    provider_service = "ParameterStore"
    parameter_arns = [
      "arn:aws:ssm:us-east-1:123456789012:parameter/platform/*"
    ]
    secret_store_name = "aws-parameters"
  }
}

tags = {
  Project   = "example"
  ManagedBy = "terraform"
}
