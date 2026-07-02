variable "cluster_name" {
  type = string
}

variable "shared_tags" {
  type = map(string)
}

variable "namespaces" {
  type = list(string)
}

variable "app_repositories" {
  type = any
}

variable "eks_cluster_arn" {
  type = string
}

variable "attach_cloudwatchagent_managedpolicy" {
  type = bool
}