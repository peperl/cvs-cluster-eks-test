// ============================================================================
// EKS Cluster Resources with Availability Zone Selection
// ============================================================================
//
// This example demonstrates how to use the availability_zone parameter
// to place EKS node groups in a specific availability zone.
//
// Key Features:
//   - Node group "01": Placed in us-east-1a (ON_DEMAND)
//   - Node group "02": Placed in us-east-1b (SPOT)
//   - Node group "03": No AZ specified (uses all available subnets)
//
// Use Cases:
//   - Cost optimization: Place nodes in specific AZs with lower costs
//   - Compliance: Ensure nodes run in specific AZs for regulatory requirements
//   - Performance: Optimize for latency by placing nodes closer to other resources
//   - Testing: Validate AZ-specific configurations
//
// ============================================================================

module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      // Node group placed in specific AZ: us-east-1a
      availability_zone = "us-east-1a"
      ami_id            = null
      ami_type          = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type     = "ON_DEMAND"
      desired_size      = 2
      disk_size         = 50
      instance_types    = ["m5.xlarge"]
      labels = {
        tier    = "cache"
        release = "stable"
        az      = "us-east-1a"
      }
      maximum_size         = 3
      minimum_size         = 2
      single_az_node_group = true // Note: availability_zone already filters to single AZ
    },
    "02" = {
      // Node group placed in specific AZ: us-east-1b
      availability_zone    = "us-east-1b"
      ami_id               = null
      ami_type             = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type        = "SPOT"
      desired_size         = 2
      disk_size            = 50
      instance_types       = ["m4.xlarge"]
      maximum_size         = 3
      minimum_size         = 2
      single_az_node_group = true
      taints = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
      labels = {
        tier = "compute"
        az   = "us-east-1b"
      }
    },
    "03" = {
      // Node group without AZ specification (uses all available subnets)
      ami_id               = null
      ami_type             = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type        = "ON_DEMAND"
      desired_size         = 1
      disk_size            = 50
      instance_types       = ["m5.large"]
      maximum_size         = 2
      minimum_size         = 1
      single_az_node_group = true
      // availability_zone is not specified - will use all subnets
      labels = {
        tier = "general"
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = var.tf_cluster_workspace
  tf_cluster_organization = var.tf_cluster_organization
  tf_cluster_id           = var.tf_cluster_id

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}
