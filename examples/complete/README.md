# Complete example

Installs the External Secrets Operator and configures three tenants, each
with its own namespaced SecretStore, service account and IAM role:

- `team-a`: reads `team-a/*` from Secrets Manager, decrypting with a
  customer managed KMS key
- `team-b`: reads `team-b/*` plus the credentials RDS manages for its
  clusters (`rds!cluster-*`)
- `platform`: reads `/platform/*` from Parameter Store instead

Replace the account IDs, cluster name and OIDC values in
[`terraform.tfvars`](./terraform.tfvars) with your own.

## Two-phase apply

The SecretStore resources need the External Secrets CRDs to exist when
Terraform builds the plan. On a cluster where the operator is not installed
yet, run:

```bash
terraform init
terraform apply -target=module.external_secrets.helm_release.this   # installs CRDs
terraform apply                                                     # creates the SecretStores
```

Later runs need a single `terraform apply`.

## Verify

```bash
kubectl -n external-secrets get pods
kubectl -n team-a get secretstore aws-secrets
kubectl -n team-a describe secretstore aws-secrets   # Status should be Valid
```

## Consuming a secret

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: db-credentials
  namespace: team-a
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: aws-secrets
    kind: SecretStore      # namespaced, never ClusterSecretStore
  target:
    name: db-credentials
  data:
    - secretKey: password
      remoteRef:
        key: team-a/db
        property: password
```
