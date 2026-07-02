variable "wait_for_vpc-cni" {}

variable "shared_tags" {
  type = map(string)
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_endpoint" {
  description = "Endpoint of associated EKS cluster"
  type        = string
}

variable "cluster_auth_base64" {
  description = "Base64 encoded CA of associated EKS cluster"
  type        = string
}

variable "vpc_security_group_ids" {
  type = list(string)
}

variable "iam_role_arn" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "ami_id" {
  type = string
}

variable "ami_type" {
  type    = string
  default = null

  validation {
    condition = var.ami_type == null ? true : contains(
      [
        "BOTTLEROCKET_x86_64",
        "BOTTLEROCKET_x86_64_NVIDIA",
        "BOTTLEROCKET_ARM_64",
        "BOTTLEROCKET_ARM_64_NVIDIA",
        "CUSTOM"
      ],
      var.ami_type
    )
    error_message = "Not a valid AMI type!"
  }
}

variable "node_key" {
  type        = string
  description = "The key of the node group in the map of node groups"
  default     = "01"
}

variable "node_group_config" {
  type = object({
    ami_id                             = optional(string)
    ami_type                           = optional(string, "BOTTLEROCKET_x86_64")
    capacity_type                      = string
    desired_size                       = number
    disk_size                          = number
    instance_types                     = list(string)
    labels                             = map(string)
    taints                             = any
    maximum_size                       = number
    minimum_size                       = number
    single_az_node_group               = bool
    additional_node_security_group_ids = list(string)
    node_group_name_override           = optional(string)
    availability_zone                  = optional(string)
  })

  description = <<-EOT
    {
      node_group_name_override = "Override node group name"
    }
    EOT

  validation {
    condition = contains(
      ["BOTTLEROCKET_x86_64", "BOTTLEROCKET_ARM_64", "BOTTLEROCKET_x86_64_NVIDIA", "BOTTLEROCKET_ARM_64_NVIDIA", "CUSTOM"],
      var.node_group_config.ami_type
    )
    error_message = "ami_type must be one of BOTTLEROCKET_x86_64, BOTTLEROCKET_ARM_64, BOTTLEROCKET_x86_64_NVIDIA, BOTTLEROCKET_ARM_64_NVIDIA, or CUSTOM."
  }

  validation {
    condition = (
      try(var.node_group_config.availability_zone, null) == null ||
      try(var.node_group_config.availability_zone, null) == "" ||
      can(regex("^[a-z]{2}-[a-z]+-[0-9]+[a-z]$", var.node_group_config.availability_zone))
    )
    error_message = "availability_zone must be a valid AWS availability zone format (e.g., 'us-east-1a', 'eu-central-1b')."
  }

}

variable "eks_cluster_service_ipv4_cidr" {
  type = string
}

variable "ebs_key" {
  type = string
}

variable "eks_cluster_version" {
  type = string
}
