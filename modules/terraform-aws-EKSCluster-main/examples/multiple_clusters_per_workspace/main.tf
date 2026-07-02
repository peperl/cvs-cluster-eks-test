module "vpc_data" {
  source  = "app.terraform.io/cvs/VPCData/aws"
  version = "~> 1.0.0"
}

// NOTE: If you are upgrading to 4.x or higher of this module, you must udpate
// the outputs.tf file in the EKSCluster workspaces to ensure they emit
// the right cluster details for the EKSClusterResources workspaces to consume.
// See https://github.com/cvs/terraform-aws-EKSCluster/issues/16

module "eks_cluster_k8s_1_31" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.4.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  k8s_version = "1.31"

  vpc_id          = module.vpc_data.id
  suffix_override = 0

  shared_tags = local.shared_tags
}

module "eks_cluster_k8s_1_32" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.4.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  k8s_version     = "1.32"
  vpc_id          = module.vpc_data.id
  suffix_override = 1

  shared_tags = local.shared_tags
}

module "eks_cluster_k8s_1_33" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.4.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  k8s_version     = "1.33"
  vpc_id          = module.vpc_data.id
  suffix_override = 2

  shared_tags = local.shared_tags
}
