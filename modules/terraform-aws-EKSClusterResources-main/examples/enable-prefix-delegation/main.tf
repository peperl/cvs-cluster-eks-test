module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  # Enable prefix delegation
  enable_prefix_delegation = true

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge", "m6i.xlarge"]
      "labels" = {
        pod-density = "high"
      }
      "maximum_size" = 5
      "minimum_size" = 2
    }
  }

  hosted_zone = "ent.example.com"
  namespaces  = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "cluster1"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics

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
