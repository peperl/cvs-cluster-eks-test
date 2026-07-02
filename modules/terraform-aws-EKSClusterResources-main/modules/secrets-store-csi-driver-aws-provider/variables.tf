variable "wait_for_node-group" {}

variable "shared_tags" {
  type = map(string)
}

variable "secrets_manager_arn" {
  type = string
}

variable "kms_key_arn_for_secrets_manager" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "namespace_for_secrets_manager" {
  type = string
}