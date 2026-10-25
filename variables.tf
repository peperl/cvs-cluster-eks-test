variable "shared_tags" {
  type        = map(string)
  description = "Shared AWS tags to apply to EKS resources."
}

variable "vpc_id" {
  type        = string
  description = "The VPC ID where the EKS cluster will be deployed."
}

variable "eks_primary_subnet_ids" {
  type        = list(string)
  description = "Primary subnet IDs for the EKS cluster."
}

variable "k8s_version" {
  type        = string
  default     = "1.35"
  description = "Kubernetes version for the EKS cluster."
}

variable "kms_key_arn" {
  type        = string
  default     = ""
  description = "Optional KMS key ARN for EKS secrets encryption."
}

variable "api_ingress_prefix_list_ids" {
  type        = list(string)
  default     = []
  description = "Optional prefix list IDs allowed to access the EKS API."
}

variable "endpoint_public_access_cidrs" {
  type        = list(string)
  default     = []
  description = "IPv4 CIDR blocks allowed to access the public EKS API endpoint. Empty disables public endpoint access."
}

variable "suffix_override" {
  type        = number
  default     = 0
  description = "Optional suffix override for cluster name generation."
}

variable "enable_cluster_creator_admin_permissions" {
  type        = bool
  default     = true
  description = "Whether to enable cluster creator admin permissions."
}
