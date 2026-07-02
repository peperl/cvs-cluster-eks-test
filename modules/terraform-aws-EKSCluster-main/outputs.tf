output "cluster_name" {
  value       = module.eks.cluster_name
  description = "The name/id of the EKS cluster. Will block on cluster creation until the cluster is really ready"
}

output "node_security_group_id" {
  value       = module.eks.node_security_group_id
  description = "ID of the node shared security group"
}

output "oidc_provider_arn" {
  value       = module.eks.oidc_provider_arn
  description = "The ARN of the OIDC Provider"
}

output "region" {
  value       = local.region
  description = "The AWS region in which the EKS cluster was created"
}

output "vpc_id" {
  value       = var.vpc_id
  description = "The shared VPC id in which the EKS cluster has been created"
}

output "shared_tags" {
  value       = var.shared_tags
  description = "The Tags which were applied to the EKS Cluster. We'll reuse them for the rest of the cluster resources"
}

output "update-kubeconfig" {
  value       = join(" ", ["aws eks update-kubeconfig --name", module.eks.cluster_name, "--region", local.region])
  description = "AWS CLI command to create kubeconfig for the EKS cluster"
}
