# Purpose is to later retrieve the AZ and ID
data "aws_subnet" "shr_subnet_eks_1" {
  vpc_id = var.vpc_id
  tags = {
    Name = "*-eks-az1"
  }
}

# Purpose is to later retrieve the AZ and ID
data "aws_subnet" "shr_subnet_eks_2" {
  vpc_id = var.vpc_id
  tags = {
    Name = "*-eks-az2"
  }
}

# Purpose is to later retrieve the AZ and ID
data "aws_subnet" "shr_subnet_eks_3" {
  vpc_id = var.vpc_id
  tags = {
    Name = "*-eks-az3"
  }
}

# Connect the VPC CNI IAM role to the aws-node k8s service account
module "vpc_cni_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name                  = "${var.cluster_name}-vpc-cni-role"
  attach_vpc_cni_policy = true
  vpc_cni_enable_ipv4   = true

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:aws-node"]
    }
  }

  tags = var.shared_tags
}

resource "kubernetes_annotations" "amazon-vpc-cni" {
  count = var.resource_adoption ? 1 : 0

  kind          = "ConfigMap"
  api_version   = "v1"
  field_manager = "TerraformAnnotations"
  force         = true

  metadata {
    namespace = "kube-system"
    name      = "amazon-vpc-cni"
  }

  annotations = {
    "meta.helm.sh/release-name"      = "aws-vpc-cni",
    "meta.helm.sh/release-namespace" = "kube-system"
  }
  depends_on = [
    helm_release.aws-vpc-cni-helm-chart
  ]
}
resource "kubernetes_labels" "amazon-vpc-cni" {
  count = var.resource_adoption ? 1 : 0

  kind          = "ConfigMap"
  api_version   = "v1"
  field_manager = "TerraformLabels"
  force         = true

  metadata {
    namespace = "kube-system"
    name      = "amazon-vpc-cni"
  }

  labels = {
    "app.kubernetes.io/managed-by" = "Helm"
  }
  depends_on = [
    helm_release.aws-vpc-cni-helm-chart
  ]
}

resource "kubernetes_annotations" "aws-node" {
  for_each = local.aws_node

  kind          = each.key
  api_version   = each.value.api
  field_manager = "TerraformAnnotations"
  force         = true

  metadata {
    namespace = each.value.namespace
    name      = "aws-node"
  }

  annotations = {
    "meta.helm.sh/release-name"      = "aws-vpc-cni",
    "meta.helm.sh/release-namespace" = "kube-system"
  }
  depends_on = [
    helm_release.aws-vpc-cni-helm-chart
  ]
}

resource "kubernetes_labels" "aws-node" {
  for_each = local.aws_node

  kind          = each.key
  api_version   = each.value.api
  field_manager = "TerraformLabels"
  force         = true

  metadata {
    namespace = each.value.namespace
    name      = "aws-node"
  }

  labels = {
    "app.kubernetes.io/managed-by" = "Helm"
  }
  depends_on = [
    helm_release.aws-vpc-cni-helm-chart
  ]
}

resource "helm_release" "aws-vpc-cni-helm-chart" {
  name       = "aws-vpc-cni"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-vpc-cni"
  namespace  = "kube-system"
  version    = "1.21.1"
  # https://artifacthub.io/packages/helm/aws/aws-vpc-cni

  values = [
    templatefile("${path.module}/values.yml", {
      aws_region               = var.region
      subnet_1                 = data.aws_subnet.shr_subnet_eks_1.id
      subnet_2                 = data.aws_subnet.shr_subnet_eks_2.id
      subnet_3                 = data.aws_subnet.shr_subnet_eks_3.id
      subnet_1_az              = data.aws_subnet.shr_subnet_eks_1.availability_zone
      subnet_2_az              = data.aws_subnet.shr_subnet_eks_2.availability_zone
      subnet_3_az              = data.aws_subnet.shr_subnet_eks_3.availability_zone
      node_security_group_id   = var.securitygroup
      irsa_role                = module.vpc_cni_irsa.arn
      resource_adoption        = var.resource_adoption ? true : false
      enable_prefix_delegation = var.enable_prefix_delegation
      # Automatically set warm_prefix_target to 1 when prefix delegation is enabled,
      # unless explicitly overridden. Set to 0 when prefix delegation is disabled.
      warm_prefix_target = var.enable_prefix_delegation ? (var.warm_prefix_target != null ? var.warm_prefix_target : 1) : 0
    })
  ]
  depends_on = [
    module.vpc_cni_irsa
  ]
}

resource "null_resource" "dependency_setter" {
  depends_on = [
    helm_release.aws-vpc-cni-helm-chart
  ]
}

removed {
  from = null_resource.patch

  lifecycle {
    destroy = false
  }
}
