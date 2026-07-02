module "efs_csi_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-efs-csi-driver-role"

  attach_efs_csi_policy = true

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:efs-csi-controller-sa"]
    }
  }

  tags = var.shared_tags
}

resource "helm_release" "efs-csi-helm-chart" {
  name       = "aws-efs-csi-driver"
  repository = "https://kubernetes-sigs.github.io/aws-efs-csi-driver"
  chart      = "aws-efs-csi-driver"
  namespace  = "kube-system"
  version    = "3.4.1" # https://github.com/kubernetes-sigs/aws-efs-csi-driver/releases

  values = [
    templatefile("${path.module}/values.yml", {
      irsa_role   = module.efs_csi_irsa_role.arn
      shared_tags = jsonencode(var.shared_tags)
    })
  ]
}
