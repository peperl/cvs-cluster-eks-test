variable "cluster_name" {
  type = string
}

variable "hosted_zone_id" {
  type = string
}

variable "external_dns_cross_account_iam_role" {
  type = string
}

variable "shared_tags" {
  type = map(string)
}

variable "wait_for_node-group" {}

variable "eks_cluster_oidc_issuer" {
  type = string
}
