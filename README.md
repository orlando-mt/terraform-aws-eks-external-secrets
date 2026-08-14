# terraform-aws-eks-external-secrets

Terraform module to install the [External Secrets Operator](https://external-secrets.io) on EKS and wire each namespace to AWS Secrets Manager or Parameter Store through its own IRSA role.

## Design

**Namespaced `SecretStore` only — `ClusterSecretStore` is deliberately not supported.**

A ClusterSecretStore is referenced by any `ExternalSecret` in any namespace, and it authenticates with a single service account. Whatever that role can read, every tenant in the cluster can read: a team with access to its own namespace can pull another team's database password just by pointing an `ExternalSecret` at it. Namespace isolation stops being enforced by IAM and becomes a naming convention.

This module gives each namespace its own SecretStore, service account and IAM role, with a policy scoped to the ARNs that tenant declares. A workload in `team-a` cannot assume `team-b`'s role — the trust policy is bound to `system:serviceaccount:team-a:<sa>` — and even if it could, the policy only allows `team-b/*`.

## Features

- One IRSA role, policy, service account and `SecretStore` **per namespace**
- Least-privilege policies built from the ARNs each tenant declares; validations reject wildcard-only access and empty policies
- Secrets Manager and Parameter Store providers, plus optional `kms:Decrypt` on customer managed keys
- Operator installed with Helm (configurable version, namespace, replicas, extra values), or skipped entirely when it is already present
- Per-tenant overrides for service account name, SecretStore name, region and IAM resource names

## Usage

```hcl
module "external_secrets" {
  source = "github.com/orlando-mt/terraform-aws-eks-external-secrets?ref=v1.0.0"

  cluster_name = module.eks.cluster_name

  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url

  chart_version = "0.10.5"

  tenants = {
    team-a = {
      secret_arns = [
        "arn:aws:secretsmanager:us-east-1:123456789012:secret:team-a/*"
      ]
      kms_key_arns = [module.kms.key_arns["secrets"]]
    }

    team-b = {
      secret_arns = [
        "arn:aws:secretsmanager:us-east-1:123456789012:secret:team-b/*"
      ]
    }
  }

  tags = {
    Project   = "my-project"
    ManagedBy = "terraform"
  }
}
```

## Two-phase apply

The `SecretStore` resources are custom resources, so their CRDs must exist when Terraform builds the plan. On a cluster without the operator, the first run needs two steps:

```bash
terraform apply -target=module.external_secrets.helm_release.this
terraform apply
```

Subsequent applies are a single command. If you prefer to avoid this entirely, install the operator separately (GitOps or a dedicated apply), set `install_operator = false`, and let this module manage only the IAM roles, service accounts and SecretStores.

> **Pairs with [terraform-aws-rds](https://github.com/orlando-mt/terraform-aws-rds) and [terraform-aws-documentdb](https://github.com/orlando-mt/terraform-aws-documentdb):** both store their master credentials in Secrets Manager with automatic rotation. Grant a tenant the `rds!cluster-*` ARN and its pods receive the rotated password as a normal Kubernetes Secret, with no static credentials anywhere.

## Examples

- [Complete](./examples/complete)

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.9.0 |
| aws | >= 5.0 |
| helm | >= 2.12, < 3.0 |
| kubernetes | >= 2.30 |

## Resources

| Name | Type |
|------|------|
| helm_release.this | resource |
| aws_iam_role.tenant | resource |
| aws_iam_policy.tenant | resource |
| aws_iam_role_policy_attachment.tenant | resource |
| kubernetes_service_account.tenant | resource |
| kubernetes_manifest.secret_store | resource |
| aws_region.current | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| cluster_name | EKS cluster name | `string` | n/a | yes |
| oidc_provider_arn | Cluster OIDC provider ARN | `string` | n/a | yes |
| oidc_provider_url | Cluster OIDC issuer URL | `string` | n/a | yes |
| tenants | Namespaces and their allowed ARNs | `map(object)` | `{}` | no |
| install_operator | Install the operator with Helm | `bool` | `true` | no |
| release_name | Helm release name | `string` | `"external-secrets"` | no |
| chart_version | Chart version | `string` | `null` (latest) | no |
| operator_namespace | Namespace for the operator | `string` | `"external-secrets"` | no |
| create_operator_namespace | Create that namespace | `bool` | `true` | no |
| install_crds | Install CRDs with the chart | `bool` | `true` | no |
| replica_count | Operator replicas | `number` | `2` | no |
| timeout | Helm timeout (seconds) | `number` | `600` | no |
| helm_values | Extra Helm values | `map(string)` | `{}` | no |
| tags | Tags for IAM resources | `map(string)` | `{}` | no |

### Per-tenant options

| Key | Description | Default |
|-----|-------------|---------|
| secret_arns | Secrets Manager ARNs allowed | `[]` |
| parameter_arns | Parameter Store ARNs allowed | `[]` |
| kms_key_arns | Customer managed keys to decrypt with | `[]` |
| provider_service | SecretsManager or ParameterStore | `SecretsManager` |
| region | Region of the secrets | current region |
| create_service_account | Create the annotated service account | `true` |
| service_account_name | Service account name | `<namespace>-external-secrets` |
| create_secret_store | Create the SecretStore | `true` |
| secret_store_name | SecretStore name | `aws-secrets` |
| role_name / policy_name | Override derived IAM names | derived |
| tags | Extra tags for the tenant | `{}` |

## Outputs

| Name | Description |
|------|-------------|
| role_arns / role_names | IRSA role per namespace |
| policy_arns | Policy per namespace |
| service_account_names | Service account per namespace |
| secret_store_names | SecretStore per namespace |
| operator_namespace | Operator namespace |
| release_status / chart_version | Helm release |
<!-- END_TF_DOCS -->

## License

MIT. See [LICENSE](./LICENSE).
