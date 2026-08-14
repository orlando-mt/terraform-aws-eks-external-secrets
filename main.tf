data "aws_region" "current" {}

locals {
  # Service account name per tenant, defaulting to <namespace>-external-secrets
  service_accounts = {
    for ns, cfg in var.tenants : ns => coalesce(cfg.service_account_name, "${ns}-external-secrets")
  }

  secret_store_names = {
    for ns, cfg in var.tenants : ns => coalesce(cfg.secret_store_name, "aws-secrets")
  }
}

# ---------------------------------------------------------------------------
# External Secrets Operator
# ---------------------------------------------------------------------------

resource "helm_release" "this" {
  count = var.install_operator ? 1 : 0

  name             = var.release_name
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = var.chart_version
  namespace        = var.operator_namespace
  create_namespace = var.create_operator_namespace

  timeout         = var.timeout
  wait            = true
  cleanup_on_fail = true

  set {
    name  = "installCRDs"
    value = tostring(var.install_crds)
  }

  set {
    name  = "replicaCount"
    value = var.replica_count
  }

  # The operator itself needs no AWS permissions: each SecretStore
  # authenticates with the tenant's own service account.
  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  dynamic "set" {
    for_each = var.helm_values
    content {
      name  = set.key
      value = set.value
    }
  }
}

# ---------------------------------------------------------------------------
# Per-tenant service accounts (annotated for IRSA)
# ---------------------------------------------------------------------------

resource "kubernetes_service_account" "tenant" {
  for_each = { for ns, cfg in var.tenants : ns => cfg if cfg.create_service_account }

  metadata {
    name      = local.service_accounts[each.key]
    namespace = each.key

    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.tenant[each.key].arn
    }

    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "app.kubernetes.io/component"  = "external-secrets"
    }
  }
}

# ---------------------------------------------------------------------------
# Per-tenant SecretStore (namespaced, never ClusterSecretStore)
#
# Requires the External Secrets CRDs to exist at plan time. See the
# "Two-phase apply" note in the README.
# ---------------------------------------------------------------------------

resource "kubernetes_manifest" "secret_store" {
  for_each = { for ns, cfg in var.tenants : ns => cfg if cfg.create_secret_store }

  manifest = {
    apiVersion = "external-secrets.io/v1beta1"
    kind       = "SecretStore"

    metadata = {
      name      = local.secret_store_names[each.key]
      namespace = each.key
    }

    spec = {
      provider = {
        aws = {
          service = each.value.provider_service
          region  = coalesce(each.value.region, data.aws_region.current.region)
          auth = {
            jwt = {
              serviceAccountRef = {
                name = local.service_accounts[each.key]
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    helm_release.this,
    kubernetes_service_account.tenant
  ]
}
