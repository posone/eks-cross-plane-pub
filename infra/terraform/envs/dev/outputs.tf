output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "oidc_issuer_url" {
  value = module.eks.oidc_issuer_url
}

output "crossplane_role_arn" {
  value = module.eks.crossplane_role_arn
}

output "ecr_repository_name" {
  value = module.eks.ecr_repository_name
}

output "ecr_repository_url" {
  value = module.eks.ecr_repository_url
}

output "ecr_repository_arn" {
  value = module.eks.ecr_repository_arn
}
