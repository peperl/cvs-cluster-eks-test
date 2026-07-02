module "vpc_data" {
  source  = "app.terraform.io/cvs/VPCData/aws"
  version = "~> 1.0.0"
}

module "eks_cluster" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.4.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  k8s_version = "1.33"
  vpc_id      = module.vpc_data.id

  // NOTE: If you are upgrading to 4.x of this module, you must update
  // the outputs.tf file in this workspace to ensure it emits the right
  // cluster details for the EKSClusterResources workspace to consume.
  // See https://github.com/cvs/terraform-aws-EKSCluster/issues/16

  shared_tags = local.shared_tags
}
