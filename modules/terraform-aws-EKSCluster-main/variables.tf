locals {
  # Form the cluster base name. Example: USVGA-EKS-
  cluster_basename = join(
    "",
    [
      local.region_code,
      "-EKS-"
    ]
  )

  # Append the suffix to the cluster name. Example: USVGA-EKS-001
  cluster_name = format("%s%03d", local.cluster_basename, var.suffix_override + 1)
}

variable "k8s_version" {
  type        = string
  default     = "1.35"
  description = "Kubernetes `<major>.<minor>` version to use for the EKS cluster (i.e.: `1.35`)"
  validation {
    condition     = contains(["1.31", "1.32", "1.33", "1.34", "1.35"], var.k8s_version)
    error_message = "Not a valid Kubernetes version! Supported versions: 1.31, 1.32, 1.33, 1.34, 1.35"

  }
}

variable "vpc_id" {
  type        = string
  description = "The shared VPC id in which the EKS cluster will operate"
}

variable "eks_primary_subnet_ids" {
  type        = list(string)
  description = "The subnet IDs used for the EKS cluster primary subnets. Provide explicit subnet IDs rather than relying on account-specific naming conventions."
}

variable "kms_key_arn" {
  type        = string
  default     = ""
  description = "Optional ARN of the KMS key used for EKS secrets encryption. Leave empty to disable provider-managed secrets encryption."
}

variable "api_ingress_prefix_list_ids" {
  type        = list(string)
  default     = []
  description = "List of prefix list IDs that should be allowed to access the EKS API. Leave empty if no prefix list based API ingress rule is required."
}

variable "endpoint_public_access_cidrs" {
  type        = list(string)
  default     = []
  description = "IPv4 CIDR blocks allowed to access the public EKS API endpoint. Empty disables public endpoint access."

  validation {
    condition = alltrue([
      for cidr in var.endpoint_public_access_cidrs : can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"
    ])
    error_message = "Each public endpoint CIDR must be a valid IPv4 CIDR and must not be 0.0.0.0/0."
  }
}

variable "suffix_override" {
  type        = number
  default     = 0
  description = "To be used in AWS accounts where there is an existing EKS cluster for the same region"
}

variable "enable_cluster_creator_admin_permissions" {
  description = <<-DESC
    If you built your cluster using a version < 2.0.0 of this module, then set this to `false`.
    The transition from `CONFIG_MAP` to `API_AND_CONFIG_MAP` will add the cluster creator access entry for you.
    Alternatively, if you built your cluster with a version > 2.0.0 of this module, then this should be set to `true`, which is also the default behavior.
  DESC
  type        = bool
  default     = true
}

variable "node_security_group_additional_rules" {
  description = <<-DESC
    Additional ingress/egress rules to attach to the node security group.
    Set `source_cluster_security_group = true` to use the cluster security group as the source
    (required for admission webhooks — e.g., cert-manager on 9443, Istio on 15017).

    Each rule key is arbitrary; rule attributes follow the aws_security_group_rule schema:
    https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule

    Example — open webhook port for cert-manager:
      ingress_webhook_9443 = {
        description                   = "Cluster API to node 9443/tcp"
        protocol                      = "tcp"
        from_port                     = 9443
        to_port                       = 9443
        type                          = "ingress"
        source_cluster_security_group = true
      }
  DESC
  default     = {}
  type        = any
}

variable "enable_scheduled_node_scaling" {
  type        = bool
  default     = true
  description = "Whether to create EventBridge schedules and a Lambda function that scale the EKS node group on a daily pattern."
}

variable "node_group_instance_type" {
  type        = string
  default     = "t3.medium"
  description = "Instance type for the default EKS managed node group."
}

variable "node_group_min_size" {
  type        = number
  default     = 0
  description = "Minimum size for the default EKS managed node group."
}

variable "node_group_max_size" {
  type        = number
  default     = 1
  description = "Maximum size for the default EKS managed node group."
}

variable "node_group_desired_size" {
  type        = number
  default     = 1
  description = "Initial desired size for the default EKS managed node group."
}
