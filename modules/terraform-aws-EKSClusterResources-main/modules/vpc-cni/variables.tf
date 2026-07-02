variable "region" {
  type = string
}

variable "securitygroup" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "shared_tags" {
  type = map(string)
}

variable "resource_adoption" {
  type    = bool
  default = true
}

variable "enable_prefix_delegation" {
  type        = bool
  default     = false
  description = <<-EOT
    Enable prefix delegation for improved pod density and IP efficiency.
    
    When enabled, the CNI plugin assigns /28 IP prefixes to instances instead of individual IPs.
    This allows significantly more pods per node and better network efficiency.
    
    REQUIREMENTS:
    - Cluster must use EC2 instance types with AWS Nitro system (most modern instances).
      Nitro instances include: t3/t3a, t4g, m5/m5a/m5n/m6i/m6a/m7i, c5/c5a/c6i, r5/r5a/r6i, 
      and newer generation types.
      See: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-types.html#ec2-nitro-instances
    
    BEST PRACTICES:
    - When enabled: use warm_prefix_target to keep prefixes ready (defaults to 1).
    - Monitor IP utilization before enabling to ensure your node groups use Nitro instances.
  EOT
}

variable "warm_prefix_target" {
  type        = number
  default     = null
  description = <<-EOT
    Number of /28 IP prefixes to keep ready in advance when prefix delegation is enabled.
    
    Only applicable when enable_prefix_delegation = true.
    If not specified, defaults to 1 when prefix delegation is enabled.
    If specified, overrides the default.
    
    Increasing this value improves cold-start pod provisioning but uses more IPs.
    Typical values: 1-3. Higher values provide faster pod launches but consume more IPs.
  EOT
}

locals {
  aws_node = {
    "DaemonSet" = {
      "api"       = "apps/v1",
      "namespace" = "kube-system"
    }
    "ClusterRole" = {
      "api"       = "rbac.authorization.k8s.io/v1",
      "namespace" = null
    }
    "ClusterRoleBinding" = {
      "api"       = "rbac.authorization.k8s.io/v1",
      "namespace" = null
    }
    "ServiceAccount" = {
      "api"       = "v1",
      "namespace" = "kube-system"
    }
  }
}
