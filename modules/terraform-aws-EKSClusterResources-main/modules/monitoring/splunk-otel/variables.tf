variable "cluster_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "splunk_hec_token" {
  type = string
}

variable "splunk_hec_destination" {
  type = string
}

variable "wait_for_node-group" {}

variable "splunk_otel_resources" {
  description = "Resource limits for the Splunk OTel agent"
  type = object({
    limits = object({
      cpu    = string
      memory = string
    })
  })
}