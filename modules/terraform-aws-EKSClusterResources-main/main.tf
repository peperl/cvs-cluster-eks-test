
data "aws_eks_cluster" "EKSCluster" {
  name = var.cluster_name
}

locals {
  eks_shared_tags      = var.cluster_shared_tags
  k8s_version_override = var.k8s_version_override == null ? data.aws_eks_cluster.EKSCluster.version : var.k8s_version_override
}

data "aws_eks_cluster_auth" "EKSCluster" {
  name = data.aws_eks_cluster.EKSCluster.id
}

module "vpc-cni" {
  source                   = "./modules/vpc-cni"
  cluster_name             = data.aws_eks_cluster.EKSCluster.id
  oidc_provider_arn        = var.cluster_oidc_provider_arn
  region                   = var.cluster_region
  resource_adoption        = var.resource_adoption
  securitygroup            = var.cluster_node_security_group_id
  shared_tags              = local.eks_shared_tags
  vpc_id                   = var.cluster_vpc_id
  enable_prefix_delegation = var.enable_prefix_delegation
  warm_prefix_target       = var.warm_prefix_target
}

module "security" {
  source                               = "./modules/security"
  app_repositories                     = var.app_repositories
  cluster_name                         = data.aws_eks_cluster.EKSCluster.id
  eks_cluster_arn                      = data.aws_eks_cluster.EKSCluster.arn
  namespaces                           = var.namespaces
  shared_tags                          = local.eks_shared_tags
  attach_cloudwatchagent_managedpolicy = var.attach_cloudwatchagent_managedpolicy
}

module "networking" {
  source = "./modules/networking"
  vpc_id = var.cluster_vpc_id
}

module "node-group" {
  for_each                      = var.node_groups_config
  source                        = "./modules/nodes"
  ami_id                        = each.value.ami_id
  ami_type                      = each.value.ami_type
  cluster_auth_base64           = data.aws_eks_cluster.EKSCluster.certificate_authority[0].data
  cluster_endpoint              = data.aws_eks_cluster.EKSCluster.endpoint
  cluster_name                  = data.aws_eks_cluster.EKSCluster.id
  eks_cluster_service_ipv4_cidr = data.aws_eks_cluster.EKSCluster.kubernetes_network_config[0].service_ipv4_cidr
  eks_cluster_version           = each.value.k8s_version_override == null ? data.aws_eks_cluster.EKSCluster.version : each.value.k8s_version_override
  iam_role_arn                  = module.security.node-role-arn
  ebs_key                       = var.ebs_key_arn
  node_group_config             = each.value
  shared_tags                   = local.eks_shared_tags
  subnet_ids                    = var.eks_primary_subnet_ids
  vpc_security_group_ids        = [var.cluster_node_security_group_id]
  wait_for_vpc-cni              = module.vpc-cni.build_status
  node_key                      = each.key
}

module "cluster-autoscaler" {
  source              = "./modules/cluster-autoscaler"
  count               = var.enable_cluster_autoscaler ? 1 : 0
  aws_region          = var.cluster_region
  cluster_name        = data.aws_eks_cluster.EKSCluster.id
  eks_cluster_version = data.aws_eks_cluster.EKSCluster.version
  oidc_provider_arn   = var.cluster_oidc_provider_arn
  shared_tags         = local.eks_shared_tags
  wait_for_node-group = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "csi-ebs-driver" {
  source              = "./modules/csi-ebs-driver"
  cluster_name        = data.aws_eks_cluster.EKSCluster.id
  ebs_key             = var.ebs_key_arn
  oidc_provider_arn   = var.cluster_oidc_provider_arn
  shared_tags         = local.eks_shared_tags
  wait_for_node-group = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "aws-load-balancer-controller" {
  source              = "./modules/aws-load-balancer-controller"
  cluster_name        = data.aws_eks_cluster.EKSCluster.id
  vpc_id              = data.aws_eks_cluster.EKSCluster.vpc_config[0].vpc_id
  oidc_provider_arn   = var.cluster_oidc_provider_arn
  shared_tags         = local.eks_shared_tags
  wait_for_node-group = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "external-dns" {
  count                               = var.hosted_zone_id != "" ? 1 : 0
  source                              = "./modules/external-dns"
  cluster_name                        = data.aws_eks_cluster.EKSCluster.id
  eks_cluster_oidc_issuer             = data.aws_eks_cluster.EKSCluster.identity[0].oidc[0].issuer
  external_dns_cross_account_iam_role = var.external_dns_cross_account_iam_role
  hosted_zone_id                      = var.hosted_zone_id
  shared_tags                         = local.eks_shared_tags
  wait_for_node-group                 = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "metrics_server" {
  count               = local.metrics_server_count
  source              = "./modules/monitoring/metrics-server"
  wait_for_node-group = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "appdynamics-cluster-agent" {
  count                   = local.appdynamics-cluster-agent_count
  source                  = "./modules/monitoring/appdynamics-cluster-agent"
  appdynamics_token       = var.appdynamics_token
  cluster_name            = data.aws_eks_cluster.EKSCluster.id
  shared_tags             = local.eks_shared_tags
  wait_for_metrics_server = module.metrics_server[0].build_status
}

module "splunk-otel" {
  source                 = "./modules/monitoring/splunk-otel"
  cluster_name           = data.aws_eks_cluster.EKSCluster.id
  splunk_hec_destination = var.splunk_hec_destination
  splunk_hec_token       = var.splunk_hec_token_k8s_events
  splunk_otel_resources  = var.splunk_otel_resources
  environment            = local.eks_shared_tags["environment-id"]
  wait_for_node-group    = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "wiz" {
  source               = "./modules/monitoring/wiz"
  cluster_name         = data.aws_eks_cluster.EKSCluster.id
  broker_client_id     = var.wiz_broker_client_id
  broker_client_secret = var.wiz_broker_secret
  wait_for_node-group  = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "secrets-store-csi-driver-aws-provider" {
  count                           = var.enable_secrets_store_aws_provider && var.secrets_manager_arn != null && var.kms_key_arn_for_secrets_manager != null && var.namespace_for_secrets_manager != null ? 1 : 0
  cluster_name                    = data.aws_eks_cluster.EKSCluster.id
  kms_key_arn_for_secrets_manager = var.kms_key_arn_for_secrets_manager
  namespace_for_secrets_manager   = var.namespace_for_secrets_manager
  oidc_provider_arn               = var.cluster_oidc_provider_arn
  secrets_manager_arn             = var.secrets_manager_arn
  shared_tags                     = local.eks_shared_tags
  source                          = "./modules/secrets-store-csi-driver-aws-provider"
  wait_for_node-group             = [for key in keys(module.node-group) : module.node-group[key].build_status]
}

module "mountpoint-s3-csi-driver" {
  count             = var.enable_s3_csi_driver ? 1 : 0
  source            = "./modules/mountpoint-s3-csi-driver"
  cluster_name      = data.aws_eks_cluster.EKSCluster.id
  oidc_provider_arn = var.cluster_oidc_provider_arn
  shared_tags       = local.eks_shared_tags
}

module "csi-efs-driver" {
  count             = var.enable_efs_csi_driver ? 1 : 0
  source            = "./modules/csi-efs-driver"
  cluster_name      = data.aws_eks_cluster.EKSCluster.id
  oidc_provider_arn = var.cluster_oidc_provider_arn
  shared_tags       = local.eks_shared_tags
}

resource "aws_eks_addon" "coredns" {
  cluster_name                = data.aws_eks_cluster.EKSCluster.id
  addon_name                  = "coredns"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [module.node-group]

  tags = local.eks_shared_tags
}
