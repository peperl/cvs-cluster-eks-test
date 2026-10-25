module "eks_cluster" {
  source = "./modules/terraform-aws-EKSCluster-main"

  shared_tags                              = var.shared_tags
  vpc_id                                   = var.vpc_id
  eks_primary_subnet_ids                   = var.eks_primary_subnet_ids
  k8s_version                              = var.k8s_version
  kms_key_arn                              = var.kms_key_arn
  api_ingress_prefix_list_ids              = var.api_ingress_prefix_list_ids
  endpoint_public_access_cidrs             = var.endpoint_public_access_cidrs
  suffix_override                          = var.suffix_override
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions
  enable_scheduled_node_scaling            = false
  node_group_instance_type                 = "t3.small"
  node_group_min_size                      = 3
  node_group_max_size                      = 3
  node_group_desired_size                  = 3
}

output "cluster_name" {
  description = "Name of the AWS EKS cluster created by the module"
  value       = module.eks_cluster.cluster_name
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN for the EKS cluster"
  value       = module.eks_cluster.oidc_provider_arn
}
