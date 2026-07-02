resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}

resource "helm_release" "secrets-store-csi-driver-provider-aws" {
  name       = "secrets-provider-aws"
  repository = "https://aws.github.io/secrets-store-csi-driver-provider-aws"
  chart      = "secrets-store-csi-driver-provider-aws"
  namespace  = "kube-system"
  version    = "2.2.1"
  # https://artifacthub.io/packages/helm/aws-secrets-manager/secrets-store-csi-driver-provider-aws
  # https://github.com/aws/secrets-store-csi-driver-provider-aws/releases

  values = [
    file("${path.module}/values-csi-driver-provider-aws.yml")
  ]

  depends_on = [null_resource.dependency_getter]
}

module "secrets_provider_aws_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name            = "${var.cluster_name}-secrets-provider-aws"
  use_name_prefix = false

  attach_external_secrets_policy        = true
  external_secrets_kms_key_arns         = [var.kms_key_arn_for_secrets_manager]
  external_secrets_secrets_manager_arns = [var.secrets_manager_arn]

  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["${var.namespace_for_secrets_manager}:secrets-provider-aws"]
    }
  }

  tags = var.shared_tags
}

resource "kubernetes_annotations" "secrets-provider-aws" {
  api_version = "v1"
  kind        = "ServiceAccount"
  force       = "true"

  metadata {
    name      = "secrets-provider-aws"
    namespace = var.namespace_for_secrets_manager
  }
  annotations = {
    "eks.amazonaws.com/role-arn" : module.secrets_provider_aws_irsa_role.arn
    "eks.amazonaws.com/sts-regional-endpoints" : "true"
  }

  depends_on = [
    kubernetes_service_account.secrets-provider-aws
  ]
}

resource "kubernetes_service_account" "secrets-provider-aws" {
  metadata {
    name      = "secrets-provider-aws"
    namespace = var.namespace_for_secrets_manager
  }

  depends_on = [null_resource.dependency_getter]
}
