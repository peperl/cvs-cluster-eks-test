variable "cluster_name" {
  type = string
}

variable "broker_client_id" {
  type = string
}

variable "broker_client_secret" {
  type      = string
  sensitive = true
}

variable "namespace" {
  type    = string
  default = "wiz"
}

variable "wait_for_node-group" {}
