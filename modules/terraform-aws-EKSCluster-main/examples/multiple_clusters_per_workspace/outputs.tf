# Example multiple cluster control planes per workspace
output "clusters" {
  value = {
    ekscluster_k8s_1_31 = {
      cluster_name           = module.eks_cluster_k8s_1_31.cluster_name
      node_security_group_id = module.eks_cluster_k8s_1_31.node_security_group_id
      oidc_provider_arn      = module.eks_cluster_k8s_1_31.oidc_provider_arn
      region                 = module.eks_cluster_k8s_1_31.region
      vpc_id                 = module.eks_cluster_k8s_1_31.vpc_id
      shared_tags            = module.eks_cluster_k8s_1_31.shared_tags
      update-kubeconfig      = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster_k8s_1_31.cluster_name, "--region", module.eks_cluster_k8s_1_31.region])
    },
    ekscluster_k8s_1_32 = {
      cluster_name           = module.eks_cluster_k8s_1_32.cluster_name
      node_security_group_id = module.eks_cluster_k8s_1_32.node_security_group_id
      oidc_provider_arn      = module.eks_cluster_k8s_1_32.oidc_provider_arn
      region                 = module.eks_cluster_k8s_1_32.region
      vpc_id                 = module.eks_cluster_k8s_1_32.vpc_id
      shared_tags            = module.eks_cluster_k8s_1_32.shared_tags
      update-kubeconfig      = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster_k8s_1_32.cluster_name, "--region", module.eks_cluster_k8s_1_32.region])
    },
    ekscluster_k8s_1_33 = {
      cluster_name           = module.eks_cluster_k8s_1_33.cluster_name
      node_security_group_id = module.eks_cluster_k8s_1_33.node_security_group_id
      oidc_provider_arn      = module.eks_cluster_k8s_1_33.oidc_provider_arn
      region                 = module.eks_cluster_k8s_1_33.region
      vpc_id                 = module.eks_cluster_k8s_1_33.vpc_id
      shared_tags            = module.eks_cluster_k8s_1_33.shared_tags
      update-kubeconfig      = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster_k8s_1_33.cluster_name, "--region", module.eks_cluster_k8s_1_33.region])
    },
  }
}

# Keeping the original outputs - to keep backward compatibility with existing clusters and workspaces.
output "cluster_name" {
  value       = module.eks_cluster_k8s_1_33.cluster_name
  description = "The name/id of the EKS cluster. Will block on cluster creation until the cluster is really ready"
}

output "node_security_group_id" {
  value       = module.eks_cluster_k8s_1_33.node_security_group_id
  description = "ID of the node shared security group"
}

output "oidc_provider_arn" {
  value       = module.eks_cluster_k8s_1_33.oidc_provider_arn
  description = "The ARN of the OIDC Provider"
}

output "region" {
  value       = module.eks_cluster_k8s_1_33.region
  description = "The AWS region in which the EKS cluster was created"
}

output "vpc_id" {
  value       = module.eks_cluster_k8s_1_33.vpc_id
  description = "The shared VPC id in which the EKS cluster has been created"
}

output "shared_tags" {
  value       = module.eks_cluster_k8s_1_33.shared_tags
  description = "The Tags which were applied to the EKS Cluster. We'll reuse them for the rest of the cluster resources"
}

output "update-kubeconfig" {
  value       = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster_k8s_1_33.cluster_name, "--region", module.eks_cluster_k8s_1_33.region])
  description = "AWS CLI command to create kubeconfig for the EKS cluster"
}
