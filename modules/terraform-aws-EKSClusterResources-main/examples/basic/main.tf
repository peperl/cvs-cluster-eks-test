module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64" # AWS-managed Bottlerocket AMI (required for K8s 1.32+)
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_id"                   = null
      "node_group_name_override" = "Example-My-Custom-Node-Group-Name" # Optional
      "ami_type"                 = "BOTTLEROCKET_x86_64"               # AWS-managed Bottlerocket AMI (required for K8s 1.32+)
      "capacity_type"            = "SPOT"
      "desired_size"             = 2
      "disk_size"                = 50
      "instance_types"           = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"             = 3
      "minimum_size"             = 2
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

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "cluster1"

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
