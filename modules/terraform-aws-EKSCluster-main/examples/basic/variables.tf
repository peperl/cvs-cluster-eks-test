// ============================================================================
// EKS CLUSTER VARIABLES
// ============================================================================
//
// This file defines the input variables required for deploying an EKS cluster
// control plane using the terraform-aws-EKSCluster Building Block.
//
// Most values should be set in parameters.auto.tfvars for your environment.
//
// ============================================================================

// ----------------------------------------------------------------------------
// VPC Configuration (REQUIRED)
// ----------------------------------------------------------------------------

variable "vpc_id" {
  type        = string
  description = <<-EOT
  VPC ID from cvs Shared VPC where the EKS cluster will be deployed.

  The cluster will use:
  - App subnets for worker nodes (deployed by EKSClusterResources module)
  - EKS subnets (100.64.64.0/18) for pod networking
  - Private API endpoint (no public access)

  Contact Cloud Platform team for your VPC ID if you don't have it.

  Example: vpc-0123456789abcdef0
  EOT

  validation {
    condition     = can(regex("^vpc-[a-z0-9]{8,}$", var.vpc_id))
    error_message = "VPC ID must be a valid AWS VPC identifier (format: vpc-xxxxxxxxx)."
  }
}

// ----------------------------------------------------------------------------
// Kubernetes Version (REQUIRED)
// ----------------------------------------------------------------------------

variable "k8s_version" {
  type        = string
  description = <<-EOT
  Kubernetes version for the EKS cluster control plane.

  Must match available cvs Golden AMI versions. Coordinate with AIDE
  Engineering for available versions.

  Supported versions (as of 2026):
  - 1.31
  - 1.32
  - 1.33
  - 1.34
  - 1.35 (recommended for new clusters)

  The EKSClusterResources module will automatically use matching AMI version
  for worker nodes.

  Example: "1.35"
  EOT

  default = "1.35"

  validation {
    condition     = can(regex("^1\\.(3[0-9])$", var.k8s_version))
    error_message = "Kubernetes version must be 1.30 or higher (format: 1.XX)."
  }
}

// ----------------------------------------------------------------------------
// AWS Region (REQUIRED)
// ----------------------------------------------------------------------------

variable "primary_region" {
  type        = string
  description = <<-EOT
  The primary AWS region where the EKS cluster will be deployed.

  Valid regions are limited to cvs Enterprise Cloud (TEC) approved regions.
  The region determines the cluster name prefix according to cvs naming
  standards (e.g., USVGA for us-east-1, USORE for us-west-2).

  Supported regions:
  - us-east-1      (USVGA - US East N. Virginia) - DEFAULT
  - us-west-2      (USORE - US West Oregon)
  - ap-northeast-1 (JPTYO - Asia Pacific Tokyo)
  - ap-southeast-1 (SGSIN - Asia Pacific Singapore)
  - eu-central-1   (DEFRA - Europe Frankfurt)
  - eu-west-1      (IEDUB - Europe Dublin)
  EOT

  default = "us-east-1"

  validation {
    condition = contains([
      "us-east-1",      // USVGA - US East (N. Virginia)
      "us-west-2",      // USORE - US West (Oregon)
      "ap-northeast-1", // JPTYO - Asia Pacific (Tokyo)
      "ap-southeast-1", // SGSIN - Asia Pacific (Singapore)
      "ap-southeast-3", // IDJKT Jakarta
      "eu-central-1",   // DEFRA - Europe (Frankfurt)
      "eu-west-1"       // IEDUB - Europe (Dublin)
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, eu-central-1, or eu-west-1"
  }
}
