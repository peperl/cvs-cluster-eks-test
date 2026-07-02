variable "appdynamics_token" {
  type = string
}

variable "shared_tags" {
  type = map(string)
}

variable "cluster_name" {
  type = string
}

variable "wait_for_metrics_server" {}
