module "ebs_csi_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-ebs-csi-driver-role"

  attach_ebs_csi_policy = true
  ebs_csi_kms_cmk_arns  = [var.ebs_key] # Accepts both ARNs and IDs

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }

  tags = var.shared_tags
}

resource "kubernetes_annotations" "default-storageclass" {
  api_version = "storage.k8s.io/v1"
  kind        = "StorageClass"
  force       = "true"

  metadata {
    name = "gp2"
  }
  annotations = {
    "storageclass.kubernetes.io/is-default-class" = "false"
  }
}

resource "helm_release" "ebs-csi-helm-chart" {
  name       = "aws-ebs-csi-driver"
  repository = "https://kubernetes-sigs.github.io/aws-ebs-csi-driver"
  chart      = "aws-ebs-csi-driver"
  namespace  = "kube-system"
  version    = "2.57.1"
  # https://artifacthub.io/packages/helm/aws-ebs-csi-driver/aws-ebs-csi-driver
  # https://github.com/kubernetes-sigs/aws-ebs-csi-driver/releases

  values = [
    templatefile("${path.module}/values.yml", {
      irsa_role   = module.ebs_csi_irsa_role.arn
      kms_key_arn = var.ebs_key
      shared_tags = jsonencode(var.shared_tags)
    })
  ]

  depends_on = [
    kubernetes_annotations.default-storageclass,
    helm_release.external-snapshotter
  ]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}

resource "helm_release" "external-snapshotter" {
  name      = "external-snapshotter"
  chart     = "${path.module}/external-snapshotter"
  namespace = "kube-system"
  # https://github.com/kubernetes-csi/external-snapshotter/tree/v6.3.4
  # The CSI external-snapshotter project does not publish a chart repo, so we are using a local chart. The version is managed in the Chart.yaml of the local chart.

  depends_on = [
    null_resource.dependency_getter
  ]
}
