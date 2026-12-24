module "eks" {
  source = "../../modules/eks"

  aws_region              = var.aws_region
  cluster_name            = var.cluster_name
  kubernetes_version      = var.kubernetes_version
  app_ecr_repository_name = var.app_ecr_repository_name
}
