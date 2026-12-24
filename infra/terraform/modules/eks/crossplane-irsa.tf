data "aws_caller_identity" "current" {}

locals {
  oidc_issuer = replace(module.eks.cluster_oidc_issuer_url, "https://", "")
  account_id  = data.aws_caller_identity.current.account_id
}

# -----------------------------------------------------------------------------
# IAM Role for Crossplane AWS Provider (IRSA)
# -----------------------------------------------------------------------------

resource "aws_iam_role" "crossplane_provider_aws" {
  name = "crossplane-provider-aws-${var.cluster_name}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = module.eks.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringLike = {
            "${local.oidc_issuer}:sub" = "system:serviceaccount:crossplane-system:provider-aws-*"
            "${local.oidc_issuer}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = {
    Project = "eks-crossplane"
  }
}

# -----------------------------------------------------------------------------
# IAM Policy for Crossplane - DynamoDB, IAM, and STS permissions
# -----------------------------------------------------------------------------

resource "aws_iam_policy" "crossplane_provider_aws" {
  name = "crossplane-provider-aws-${var.cluster_name}"
  path = "/crossplane/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DynamoDBManagement"
        Effect = "Allow"
        Action = "dynamodb:*"
        Resource = [
          "arn:aws:dynamodb:*:${local.account_id}:table/sample-api-*"
        ]
      },
      {
        Sid    = "DynamoDBList"
        Effect = "Allow"
        Action = [
          "dynamodb:ListTables",
          "dynamodb:DescribeLimits",
          "dynamodb:ListTagsOfResource"
        ]
        Resource = "*"
      },
      {
        Sid    = "IAMManagement"
        Effect = "Allow"
        Action = [
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:CreatePolicy",
          "iam:DeletePolicy",
          "iam:GetRole",
          "iam:GetPolicy",
          "iam:GetPolicyVersion",
          "iam:ListAttachedRolePolicies",
          "iam:ListRolePolicies",
          "iam:ListPolicyVersions",
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:PassRole",
          "iam:TagRole",
          "iam:UpdateAssumeRolePolicy"
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/crossplane-*",
          "arn:aws:iam::${local.account_id}:role/crossplane/*",
          "arn:aws:iam::${local.account_id}:policy/crossplane-*",
          "arn:aws:iam::${local.account_id}:policy/crossplane/*"
        ]
      },
      {
        Sid    = "STSAssumeRole"
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Resource = [
          "arn:aws:iam::${local.account_id}:role/crossplane-provider-aws-${var.cluster_name}"
        ]
      }
    ]
  })

  tags = {
    Project = "eks-crossplane"
  }
}

resource "aws_iam_role_policy_attachment" "crossplane_provider_aws" {
  role       = aws_iam_role.crossplane_provider_aws.name
  policy_arn = aws_iam_policy.crossplane_provider_aws.arn
}
