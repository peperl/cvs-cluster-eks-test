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

variable "vpc_id" {
  type = string
}
