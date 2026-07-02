locals {
  cluster_vars = regex("https://oidc.eks.(?P<region>[a-z0-9-]+).amazonaws.com/id/(?P<uuid>[A-Z0-9]+)", var.eks_cluster_oidc_issuer)
}

data "aws_caller_identity" "current" {
}

resource "aws_iam_policy" "eks_external_dns_iam_policy" {
  name = "AllowExternalDNSUpdates-${var.cluster_name}"
  policy = templatefile("${path.module}/AllowExternalDNSUpdates.tftpl", {
    cross_account_iam_role = var.external_dns_cross_account_iam_role
  })
  tags = var.shared_tags
}

resource "aws_iam_role" "eks_external_dns_iam_role" {
  name = "AmazonEKSExternalDNSRole-${var.cluster_name}"
  assume_role_policy = templatefile("${path.module}/AmazonEKSExternalDNSRole.tftpl", {
    aws_account      = data.aws_caller_identity.current.account_id
    eks_cluster_uuid = local.cluster_vars.uuid
    eks_region_code  = local.cluster_vars.region
  })
  tags = var.shared_tags
}

resource "aws_iam_role_policy_attachment" "eks_external_dns_iam_policy" {
  role       = aws_iam_role.eks_external_dns_iam_role.name
  policy_arn = aws_iam_policy.eks_external_dns_iam_policy.arn
}

# https://artifacthub.io/packages/helm/external-dns/external-dns/1.19.0
resource "helm_release" "eks_external-dns-helm-chart" {
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  namespace  = "kube-system"
  version    = "1.20.0"

  values = [
    templatefile("${path.module}/values.yml", {
      aws_irsa               = aws_iam_role.eks_external_dns_iam_role.arn
      hosted_zone_id         = var.hosted_zone_id
      cross_account_iam_role = var.external_dns_cross_account_iam_role
    })
  ]

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}
