# Retrieve the ARN for the AdministratorAccess permission set
data "aws_iam_roles" "AdministratorAccess" {
  name_regex  = "AWSReservedSSO_AdministratorAccess_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _MasterAdmin permission set
data "aws_iam_roles" "_MasterAdmin" {
  name_regex  = "AWSReservedSSO__MasterAdmin_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _TECAdmin-Dev permission set
data "aws_iam_roles" "_TECAdmin-Dev" {
  name_regex  = "AWSReservedSSO__TECAdmin-Dev_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _TECAdmin-TestProd permission set
data "aws_iam_roles" "_TECAdmin-TestProd" {
  name_regex  = "AWSReservedSSO__TECAdmin-TestProd_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _Developer-Dev permission set
data "aws_iam_roles" "_Developer-Dev" {
  name_regex  = "AWSReservedSSO__Developer-Dev_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _Developer-TestProd permission set
data "aws_iam_roles" "_Developer-TestProd" {
  name_regex  = "AWSReservedSSO__Developer-TestProd_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _PlatformOps-Dev permission set
data "aws_iam_roles" "_PlatformOps-Dev" {
  name_regex  = "AWSReservedSSO__PlatformOps-Dev_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Retrieve the ARN for the _PlatformOps-TestProd permission set
data "aws_iam_roles" "_PlatformOps-TestProd" {
  name_regex  = "AWSReservedSSO__PlatformOps-TestProd_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# Create a ClusterRole which allows access to the AWS EKS Console
resource "kubernetes_cluster_role" "eks-console-dashboard-full-access-clusterrole" {
  metadata {
    name = "eks-console-dashboard-full-access-clusterrole"
  }

  rule {
    api_groups = [""]
    resources = [
      "nodes", "namespaces", "pods", "pods/log", "configmaps", "endpoints", "events", "limitranges",
      "persistentvolumes", "persistentvolumeclaims", "podtemplates", "replicationcontrollers",
      "resourcequotas"
    ]
    verbs = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["apps"]
    resources  = ["deployments", "daemonsets", "statefulsets", "replicasets"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["batch"]
    resources  = ["jobs"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["coordination.k8s.io"]
    resources  = ["leases"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["discovery.k8s.io"]
    resources  = ["endpointslices"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["events.k8s.io"]
    resources  = ["events"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["extensions"]
    resources  = ["daemonsets", "deployments", "ingresses", "networkpolicies", "replicasets"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["ingresses", "networkpolicies", "ingressclasses"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["policy"]
    resources  = ["poddisruptionbudgets"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["rbac.authorization.k8s.io"]
    resources  = ["rolebindings", "roles"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["storage.k8s.io"]
    resources  = ["csistoragecapacities", "storageclasses"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["snapshot.storage.k8s.io"]
    resources  = ["volumesnapshotclasses"]
    verbs      = ["get", "list", "watch"]
  }
}

# Bind the above ClusterRole to the "eks-console-dashboard-full-access-group" Group
resource "kubernetes_cluster_role_binding" "eks-console-dashboard-full-access-binding" {
  metadata {
    name = "eks-console-dashboard-full-access-binding"
  }
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "eks-console-dashboard-full-access-clusterrole"
  }
  subject {
    kind      = "Group"
    name      = "eks-console-dashboard-full-access-group"
    api_group = "rbac.authorization.k8s.io"
  }
  depends_on = [
    kubernetes_cluster_role.eks-console-dashboard-full-access-clusterrole
  ]
}

resource "aws_eks_access_entry" "AdministratorAccess" {
  count = length(data.aws_iam_roles.AdministratorAccess.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles.AdministratorAccess.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "MasterAdmin" {
  count = length(data.aws_iam_roles._MasterAdmin.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._MasterAdmin.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "TECAdmin-Dev" {
  count = length(data.aws_iam_roles._TECAdmin-Dev.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._TECAdmin-Dev.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "TECAdmin-TestProd" {
  count = length(data.aws_iam_roles._TECAdmin-TestProd.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._TECAdmin-TestProd.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "PlatformOps-Dev" {
  count = length(data.aws_iam_roles._PlatformOps-Dev.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._PlatformOps-Dev.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "PlatformOps-TestProd" {
  count = length(data.aws_iam_roles._PlatformOps-TestProd.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._PlatformOps-TestProd.arns)[0]
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.TEC_Administrators_cluster_role_binding]
}

resource "aws_eks_access_entry" "Developer-Dev" {
  count = length(data.aws_iam_roles._Developer-Dev.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._Developer-Dev.arns)[0]
  kubernetes_groups = ["eks-console-dashboard-full-access-group", "application:admins"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.eks-console-dashboard-full-access-binding, kubernetes_role_binding.application_namespace_access_role_binding]
}

resource "aws_eks_access_entry" "Developer-TestProd" {
  count = length(data.aws_iam_roles._Developer-TestProd.arns) > 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = tolist(data.aws_iam_roles._Developer-TestProd.arns)[0]
  kubernetes_groups = ["eks-console-dashboard-full-access-group", "application:admins"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.eks-console-dashboard-full-access-binding, kubernetes_role_binding.application_namespace_access_role_binding]
}

resource "aws_eks_access_entry" "GitHub-CICD" {
  count = length(var.app_repositories) != 0 ? 1 : 0

  cluster_name      = var.cluster_name
  principal_arn     = aws_iam_role.GitHub-CD[0].arn
  kubernetes_groups = ["TEC-Administrators"]
  type              = "STANDARD"
  tags              = var.shared_tags

  depends_on = [kubernetes_cluster_role_binding.eks-console-dashboard-full-access-binding, kubernetes_role_binding.application_namespace_access_role_binding]
}

# Create namespaces for the Product Team
resource "kubernetes_namespace" "application_namespaces" {
  for_each = toset(var.namespaces)

  metadata {
    name = each.key
  }
}

# Create Roles for the Product Team to access their namespaces
resource "kubernetes_role" "application_namespace_access_role" {
  for_each = toset(var.namespaces)

  metadata {
    name      = "namespace-${each.key}-access-role"
    namespace = each.key
  }

  rule {
    api_groups = ["*"]
    resources  = ["*"]
    verbs      = ["*"]
  }

  depends_on = [
    kubernetes_namespace.application_namespaces
  ]
}

# Bind the above Roles to the "application:admins" Group
resource "kubernetes_role_binding" "application_namespace_access_role_binding" {
  for_each = toset(var.namespaces)

  metadata {
    name      = "namespace-${each.key}-access-role-binding"
    namespace = each.key
  }
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = "namespace-${each.key}-access-role"
  }
  subject {
    kind      = "Group"
    name      = "application:admins"
    api_group = "rbac.authorization.k8s.io"
  }

  depends_on = [
    kubernetes_namespace.application_namespaces,
    kubernetes_role.application_namespace_access_role
  ]
}

# 4.1.7 Avoid use of system:masters group - https://workbench.cisecurity.org/sections/1282198/recommendations/2584621
resource "kubernetes_cluster_role_binding" "TEC_Administrators_cluster_role_binding" {
  metadata {
    name = "TEC-Administrators-cluster-role-binding"
  }
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }
  subject {
    kind      = "Group"
    name      = "TEC-Administrators"
    api_group = "rbac.authorization.k8s.io"
  }
}
