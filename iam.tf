locals {
  oidc_issuer = replace(var.oidc_provider_url, "https://", "")
}

# ---------------------------------------------------------------------------
# One IRSA role per tenant, trusted only by that namespace's service account
# ---------------------------------------------------------------------------

resource "aws_iam_role" "tenant" {
  for_each = var.tenants

  name        = coalesce(each.value.role_name, "${var.cluster_name}-eso-${each.key}")
  description = "External Secrets access for namespace ${each.key} on ${var.cluster_name}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Federated = var.oidc_provider_arn }
        Action    = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            # Scoped to this namespace's service account only: a workload in
            # another namespace cannot assume this role.
            "${local.oidc_issuer}:sub" = "system:serviceaccount:${each.key}:${local.service_accounts[each.key]}"
            "${local.oidc_issuer}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    each.value.tags,
    {
      Component = "external-secrets"
      Namespace = each.key
    }
  )
}

# ---------------------------------------------------------------------------
# Read-only permissions, scoped to the ARNs each tenant declares
# ---------------------------------------------------------------------------

resource "aws_iam_policy" "tenant" {
  for_each = var.tenants

  name        = coalesce(each.value.policy_name, "${var.cluster_name}-eso-${each.key}")
  description = "Read secrets allowed for namespace ${each.key}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      length(each.value.secret_arns) > 0 ? [
        {
          Sid    = "ReadSecretsManager"
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue",
            "secretsmanager:DescribeSecret",
            "secretsmanager:ListSecretVersionIds"
          ]
          Resource = each.value.secret_arns
        }
      ] : [],
      length(each.value.parameter_arns) > 0 ? [
        {
          Sid    = "ReadParameterStore"
          Effect = "Allow"
          Action = [
            "ssm:GetParameter",
            "ssm:GetParameters",
            "ssm:GetParametersByPath",
            "ssm:DescribeParameters"
          ]
          Resource = each.value.parameter_arns
        }
      ] : [],
      length(each.value.kms_key_arns) > 0 ? [
        {
          Sid      = "DecryptWithCustomerKeys"
          Effect   = "Allow"
          Action   = ["kms:Decrypt", "kms:DescribeKey"]
          Resource = each.value.kms_key_arns
        }
      ] : []
    )
  })

  tags = merge(var.tags, each.value.tags)
}

resource "aws_iam_role_policy_attachment" "tenant" {
  for_each = var.tenants

  role       = aws_iam_role.tenant[each.key].name
  policy_arn = aws_iam_policy.tenant[each.key].arn
}
