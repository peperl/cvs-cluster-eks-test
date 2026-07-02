module "cluster_autoscaler_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-cluster-as"

  attach_cluster_autoscaler_policy = true
  cluster_autoscaler_cluster_names = [var.cluster_name]

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:cluster-autoscaler"]
    }
  }

  tags = var.shared_tags
}

resource "helm_release" "eks_cluster-autoscaler-helm-chart" {
  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  namespace  = "kube-system"
  version    = "9.56.0"
  # https://artifacthub.io/packages/helm/cluster-autoscaler/cluster-autoscaler

  values = [
    templatefile("${path.module}/values.yml", {
      aws_irsa     = module.cluster_autoscaler_irsa_role.arn
      aws_region   = var.aws_region
      cluster_name = var.cluster_name
      image_tag    = local.cluster_autoscaler_image_tag_map[var.eks_cluster_version]
    })
  ]
  depends_on = [null_resource.dependency_getter]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}
