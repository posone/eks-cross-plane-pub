variable "aws_region" {
  type    = string
  default = "eu-central-1"
}

variable "cluster_name" {
  type    = string
  default = "eks-crossplane-dev"
}

variable "kubernetes_version" {
  type    = string
  default = "1.35"
}

variable "app_ecr_repository_name" {
  type    = string
  default = "sample-api"
}
