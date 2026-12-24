output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.eks.cluster_endpoint
}

output "oidc_provider_arn" {
  description = "ARN of the OIDC provider for IRSA"
  value       = module.eks.oidc_provider_arn
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL for the EKS cluster"
  value       = module.eks.cluster_oidc_issuer_url
}

output "cluster_certificate_authority_data" {
  description = "Base64 encoded certificate data for the cluster"
  value       = module.eks.cluster_certificate_authority_data
}

output "crossplane_role_arn" {
  description = "IAM role ARN for Crossplane AWS provider (IRSA)"
  value       = aws_iam_role.crossplane_provider_aws.arn
}

output "ecr_repository_name" {
  description = "ECR repository name for app images"
  value       = aws_ecr_repository.sample_api.name
}

output "ecr_repository_url" {
  description = "ECR repository URL for app images"
  value       = aws_ecr_repository.sample_api.repository_url
}

output "ecr_repository_arn" {
  description = "ECR repository ARN for app images"
  value       = aws_ecr_repository.sample_api.arn
}
