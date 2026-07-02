module "aws_load_balancer_controller_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-aws-lb-controller"

  attach_load_balancer_controller_policy = true

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:aws-load-balancer-controller"]
    }
  }

  tags = var.shared_tags
}

resource "helm_release" "aws-load-balancer-controller-helm-chart" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  namespace  = "kube-system"
  version    = "1.17.1"
  # https://artifacthub.io/packages/helm/aws/aws-load-balancer-controller
  # https://github.com/kubernetes-sigs/aws-load-balancer-controller/releases

  values = [
    templatefile("${path.module}/values.yml", {
      aws_irsa     = module.aws_load_balancer_controller_irsa_role.arn
      cluster_name = var.cluster_name
      vpc_id       = var.vpc_id
      shared_tags  = jsonencode(var.shared_tags)
    })
  ]
  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "kubernetes_labels" "aws_load_balancer_controller_label" {
  api_version = "v1"
  kind        = "ServiceAccount"
  metadata {
    name      = "aws-load-balancer-controller"
    namespace = "kube-system"
  }
  labels = {
    "app.kubernetes.io/component" = "controller"
  }

  depends_on = [
    helm_release.aws-load-balancer-controller-helm-chart
  ]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}
