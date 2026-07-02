locals {
  cluster_autoscaler_image_tag_map = {
    // https://artifacthub.io/packages/helm/cluster-autoscaler/cluster-autoscaler/
    // https://github.com/kubernetes/autoscaler/releases?q=cluster-autoscaler-1.34
    // https://github.com/kubernetes/autoscaler/releases?q=cluster-autoscaler-1.35
    "1.35" = "1.35.0"
    "1.34" = "1.34.3"
    "1.33" = "1.33.0"
    "1.32" = "1.32.2"
    "1.31" = "1.31.1"
    "1.30" = "1.30.1"
    "1.29" = "1.29.3"
    "1.28" = "1.28.5"
    "1.27" = "1.27.8"
  }
}

variable "cluster_name" {
  type = string
}

variable "shared_tags" {
  type = map(string)
}

variable "wait_for_node-group" {}

variable "oidc_provider_arn" {
  type = string
}

variable "eks_cluster_version" {
  type = string
}

variable "aws_region" {
  type = string
}
