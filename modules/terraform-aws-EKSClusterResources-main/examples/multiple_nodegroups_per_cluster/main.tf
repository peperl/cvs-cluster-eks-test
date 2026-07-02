### Node Group Configuration ###
# Each cluster could be configured with a different set of node groups.
# Following node group AMI types are supported:
# - BOTTLEROCKET_x86_64
# - BOTTLEROCKET_x86_64_NVIDIA
# - BOTTLEROCKET_ARM64
# - BOTTLEROCKET_ARM64_NVIDIA
# - CUSTOM

module "eks-cluster-resources1" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    ### Standard Golden AMI Node Group ###
    "01" = {
      "ami_id"         = null
      "ami_type"       = "CUSTOM" # This will pick the latest AMI from SSM parameters - /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"             = 3
      "minimum_size"             = 2
      "single_az_node_group"     = true
      "node_group_name_override" = null
    },
    ### Bottlerocket Node Group - Standard On-Demand - Suitable for the most use cases ###
    "02" = {
      "ami_id"                   = null
      "node_group_name_override" = "Example-My-Custom-Node-Group-Name" # Optional
      "ami_type"                 = "BOTTLEROCKET_x86_64"               # BOTTLEROCKET_x86_64, BOTTLEROCKET_ARM64
      "capacity_type"            = "ON_DEMAND"
      "desired_size"             = 2
      "disk_size"                = 50
      "instance_types"           = ["m5.xlarge"] # For ARM64, use ["m6g.xlarge", "m6gd.xlarge"] or other ARM64 instance types
      "labels" = {
        bottlerocket = "true"
        tier         = "cache"
        release      = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    ### Bottlerocket GPU Optimized node group example - Standard On-Demand ###
    "03" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64_NVIDIA" # BOTTLEROCKET_x86_64_NVIDIA, BOTTLEROCKET_ARM64_NVIDIA
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["g4dn.xlarge", "g4dn.2xlarge"] # For ARM64 NVIDIA, use ["g5g.xlarge", "g5g.2xlarge"] or other ARM64 instance types
      "labels" = {
        "bottlerocket"           = "true"
        "nvidia.com/gpu.present" = "true"
      }
      "maximum_size" = 3
      "minimum_size" = 2
      "taints" = {
        gpu = {
          key    = "nvidia.com/gpu"
          value  = "present"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    },
    ### Standard AMI SPOT instance example
    "04" = {
      "ami_id"               = null
      "ami_type"             = "CUSTOM"
      "capacity_type"        = "SPOT"
      "desired_size"         = 2
      "disk_size"            = 50
      "instance_types"       = ["m5.xlarge"]
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    },
    ### Bottlerocket SPOT instance example ###
    "05" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  # If you are using AppDynamics, you can provide the AppDynamics token here
  # Otherwise, you can remove the appdynamics_token variable from the module
  appdynamics_token = var.appdynamics_token

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # Cluster ID is named indentifier of the cluster referenced in output of the Control Plane module
  # Please check the output of the Control Plane module to get the correct cluster ID
  tf_cluster_id = "cluster1"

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
