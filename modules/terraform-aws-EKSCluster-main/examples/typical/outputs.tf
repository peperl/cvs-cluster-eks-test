# Example multiple cluster control planes per workspace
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
    },
  }
}

# Keeping the original outputs - to keep backward compatibility with existing clusters and workspaces.
output "cluster_name" {
  value       = module.eks_cluster.cluster_name
  description = "The name/id of the EKS cluster. Will block on cluster creation until the cluster is really ready"
}

output "node_security_group_id" {
  value       = module.eks_cluster.node_security_group_id
  description = "ID of the node shared security group"
}

output "oidc_provider_arn" {
  value       = module.eks_cluster.oidc_provider_arn
  description = "The ARN of the OIDC Provider"
}

output "region" {
  value       = module.eks_cluster.region
  description = "The AWS region in which the EKS cluster was created"
}

output "vpc_id" {
  value       = module.eks_cluster.vpc_id
  description = "The shared VPC id in which the EKS cluster has been created"
}

output "shared_tags" {
  value       = module.eks_cluster.shared_tags
  description = "The Tags which were applied to the EKS Cluster. We'll reuse them for the rest of the cluster resources"
}

output "update-kubeconfig" {
  value       = join(" ", ["aws eks update-kubeconfig --name", module.eks_cluster.cluster_name, "--region", module.eks_cluster.region])
  description = "AWS CLI command to create kubeconfig for the EKS cluster"
}
