module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  namespaces = [
    "app"
  ]

  app_repositories = [
    "Name-of-app-repository"
  ]

  size_override = true

  // AMI ID could be contraindication to upgrade of nodegroup k8s version, so we set it to null. In this case, the module will use the latest AMI from SSM parameters of type BOTTLEROCKET.
  // Use parameter k8s_version_override if you wish to override the EKS version.
  node_groups_config = {
    "0" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "instance_types" = ["m5.8xlarge"]
      "disk_size"      = 500
      "desired_size"   = 1
      "minimum_size"   = 1
      "maximum_size"   = 1
    }
  }

  hosted_zone = "ent.example.com"

  tf_cluster_workspace    = "Name-of-terraform-workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "eks-cluster"

  # Splunk Tokens must be configured via Variables Sets in the Workspace
  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  # WIZ Tokens must be configured via Variables Sets in the Workspace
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

# Splunk HEC Tokens, Wiz Tokens, and SecTools integrations are configured as Variable Sets
# See variables.tf for declarations
