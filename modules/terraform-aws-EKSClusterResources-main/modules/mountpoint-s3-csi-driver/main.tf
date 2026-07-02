module "s3_csi_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-S3-CSI-DriverRole"

  attach_mountpoint_s3_csi_policy = true
  mountpoint_s3_csi_bucket_arns   = ["arn:aws:s3:::*"]
  mountpoint_s3_csi_path_arns     = ["arn:aws:s3:::*/*"]

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:s3-csi-driver-sa"]
    }
  }

  tags = var.shared_tags
}

resource "helm_release" "s3-csi-helm-chart" {
  name       = "aws-mountpoint-s3-csi-driver"
  repository = "https://awslabs.github.io/mountpoint-s3-csi-driver"
  chart      = "aws-mountpoint-s3-csi-driver"
  namespace  = "kube-system"
  version    = "2.4.1"
  # https://artifacthub.io/packages/helm/aws-mountpoint-s3-csi-driver/aws-mountpoint-s3-csi-driver
  # https://github.com/awslabs/mountpoint-s3-csi-driver/releases

  values = [
    templatefile("${path.module}/values.yml", {
      irsa_role   = module.s3_csi_irsa_role.arn
      shared_tags = jsonencode(var.shared_tags)
    })
  ]
}
