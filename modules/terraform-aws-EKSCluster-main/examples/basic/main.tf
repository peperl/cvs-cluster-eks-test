// ============================================================================
// EKS CLUSTER CONTROL PLANE CONFIGURATION
// ============================================================================
//
// This example demonstrates deploying an EKS control plane using the
// terraform-aws-EKSCluster Building Block.
//
// 🎯 WHAT THIS CREATES:
//
//   ✓ EKS cluster control plane (Kubernetes API server, etcd)
//   ✓ Private API endpoint (accessible only from cvs networks)
//   ✓ OIDC provider for IAM Roles for Service Accounts (IRSA)
//   ✓ Cluster and node security groups
//   ✓ CloudWatch logging for cluster audit logs
//   ✓ KMS encryption for Kubernetes secrets
//
// ⚠️  IMPORTANT: TWO-WORKSPACE DEPLOYMENT
//
//   This module creates ONLY the control plane. You must deploy a second
//   workspace with terraform-aws-EKSClusterResources for:
//   - Worker nodes (managed node groups)
//   - Kubernetes controllers (ALB controller, cluster autoscaler, etc.)
//   - Storage drivers (EBS CSI, EFS CSI, Secrets Manager CSI)
//   - Monitoring agents (Splunk, Wiz, AppDynamics)
//
//   Why? See: docs/explanation/two-workspace-architecture.md in this repository
//
// 📋 PREREQUISITES:
//
//   Before deploying this module, ensure you have:
//
//   1. ✅ Terraform Cloud workspaces created via Harness IDP workflow
//      → Documentation: https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline
//      → Provisioner: https://app.harness.io/ng/account/etUzqvIyRSixpOWJqF4_Qg/module/idp/create/templates/account/Terraform_Cloud_Workspace_Provisioner_v3
//
//   2. ✅ VPC ID from cvs Shared VPC
//      → Contact Cloud Platform team if you don't have this
//
//   3. ✅ Appropriate tags in shared-tags.tf
//      → APMS-ID, Application-Name, Environment, Owner are required
//
//   4. ✅ Updated terraform.tf with your workspace name
//      → Uncomment the workspaces block
//      → Set workspace name from Terraform Cloud
//
// 📖 DOCUMENTATION:
//
//   • This repo docs:   docs/ (tutorials, how-to, explanation, ADRs)
//   • Data plane docs:   https://github.com/cvs/terraform-aws-EKSClusterResources
//   • User guide:        https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide
//   • AWS EKS docs:      https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html
//
// ============================================================================
// EKS CONTROL PLANE
// ============================================================================

module "eks_cluster" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.4.0" // # Use latest 5.x version  // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  # ──────────────────────────────────────────────────────────────────────────
  # REQUIRED: cvs Standard Tags
  # ──────────────────────────────────────────────────────────────────────────
  # These tags are used for cost allocation, compliance, and cluster naming.
  # The cluster name is auto-generated from these tags following cvs naming
  # conventions: <REGION_CODE><APMS_ID>-EKS-<ENV><SEQ>
  # Example: USVGA12345-EKS-D001
  #
  # See: shared-tags.tf for tag definitions

  shared_tags = local.shared_tags

  # ──────────────────────────────────────────────────────────────────────────
  # REQUIRED: VPC Configuration
  # ──────────────────────────────────────────────────────────────────────────
  # VPC ID from cvs Shared VPC where the cluster will be deployed.
  # Contact Cloud Platform team for your VPC ID if you don't have it.
  #
  # The cluster uses:
  # - App subnets for worker nodes
  # - EKS subnets (100.64.64.0/18) for pod networking
  # - Private API endpoint (no public access)

  vpc_id = var.vpc_id # Set in parameters.auto.tfvars

  # ──────────────────────────────────────────────────────────────────────────
  # REQUIRED: Kubernetes Version
  # ──────────────────────────────────────────────────────────────────────────
  # Must match available cvs Golden AMI versions.
  # Coordinate with AIDE Engineering for available versions.
  #
  # Supported versions: see validation block in variables.tf
  # AWS EKS version lifecycle: https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html
  # Note: kubectl client version must be within one minor version of the cluster;
  # see https://kubernetes.io/releases/version-skew-policy/

  k8s_version = var.k8s_version # Default: "1.31" (see variables.tf)

  # ──────────────────────────────────────────────────────────────────────────
  # OPTIONAL: Additional Security Group Rules
  # ──────────────────────────────────────────────────────────────────────────
  # Add custom security group rules for node communication.
  # Common use cases:
  # - Admission webhook ports (e.g., cert-manager on 9443)
  # - Monitoring agents (e.g., Prometheus on 9100)
  # - Service mesh control planes (e.g., Istio on 15017)
  #
  # Default rules already include:
  # - Node-to-node on ephemeral ports (1025-65535)
  # - Control plane to nodes on 443, 8443, 9443, 10250
  #
  # Uncomment and customize as needed:

  # node_security_group_additional_rules = {
  #   # Example: cert-manager webhook
  #   ingress_webhook_9443 = {
  #     description                   = "Cluster API to node 9443/tcp webhook"
  #     protocol                      = "tcp"
  #     from_port                     = 9443
  #     to_port                       = 9443
  #     type                          = "ingress"
  #     source_cluster_security_group = true
  #   }
  #
  #   # Example: Custom application webhook
  #   ingress_webhook_8000 = {
  #     description                   = "Cluster API to node 8000/tcp webhook"
  #     protocol                      = "tcp"
  #     from_port                     = 8000
  #     to_port                       = 8000
  #     type                          = "ingress"
  #     source_cluster_security_group = true
  #   }
  #
  #   # Example: Allow access from specific security group (e.g., database)
  #   ingress_from_database = {
  #     description              = "Allow node to database communication"
  #     protocol                 = "tcp"
  #     from_port                = 5432
  #     to_port                  = 5432
  #     type                     = "ingress"
  #     source_security_group_id = "sg-0123456789abcdef0"
  #   }
  # }
}

// ============================================================================
// REQUIRED OUTPUTS FOR EKSCLUSTERRESOURCES MODULE
// ============================================================================
//
// These outputs are consumed by the terraform-aws-EKSClusterResources module
// via the tfe_outputs data source. DO NOT REMOVE OR RENAME.
//

output "cluster_name" {
  description = "EKS cluster name (auto-generated from shared_tags)"
  value       = module.eks_cluster.cluster_name
}

# output "cluster_endpoint" {
#   description = "EKS cluster API endpoint"
#   value       = module.eks_cluster.cluster_endpoint
# }

# output "cluster_ca_cert" {
#   description = "EKS cluster certificate authority data (base64 encoded)"
#   value       = module.eks_cluster.cluster_certificate_authority_data
#   sensitive   = true
# }

output "oidc_provider_arn" {
  description = "OIDC provider ARN for IRSA (IAM Roles for Service Accounts)"
  value       = module.eks_cluster.oidc_provider_arn
}

output "node_security_group_id" {
  description = "Security group ID for EKS worker nodes"
  value       = module.eks_cluster.node_security_group_id
}

output "vpc_id" {
  description = "VPC ID where cluster is deployed"
  value       = module.eks_cluster.vpc_id
}

output "shared_tags" {
  description = "Shared tags propagated to all resources"
  value       = local.shared_tags
}

output "clusters" {
  value = {
    cluster1 = {
      cluster_name           = module.eks_cluster.cluster_name
      node_security_group_id = module.eks_cluster.node_security_group_id
      oidc_provider_arn      = module.eks_cluster.oidc_provider_arn
      region                 = module.eks_cluster.region
      vpc_id                 = module.eks_cluster.vpc_id
      shared_tags            = module.eks_cluster.shared_tags
      update-kubeconfig      = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster.cluster_name, "--region", module.eks_cluster.region])
    }
  }
}

// ============================================================================
// NEXT STEPS
// ============================================================================
//
// After successfully deploying this control plane:
//
// 1. Verify the cluster was created:
//    → Check Terraform Cloud run logs
//    → Verify in AWS Console: EKS > Clusters
//    → Note the cluster name from outputs (e.g., USVGA12345-EKS-D001)
//
// 2. Deploy cluster resources (worker nodes, controllers, monitoring):
//    → Create second workspace: iac/dev/eks-cluster-resources/
//    → Use terraform-aws-EKSClusterResources module
//    → Link to this workspace via tf_cluster_workspace variable
//    → See: https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/docs/how-to/setup-kubectl-access.md
//
// 3. Configure kubectl access and deploy applications:
//    → See: https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main/docs/how-to
//    → cvs EKS User Guide: https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide
//
// ============================================================================
