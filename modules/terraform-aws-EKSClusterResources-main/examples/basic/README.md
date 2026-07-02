# Basic EKS Cluster Resources Example

This example demonstrates the basic usage of the EKS Cluster Resources module with **Kubernetes 1.32+ clusters**.

## Requirements

- **Kubernetes version**: 1.32 or higher
- **AMI type**: Bottlerocket only (CUSTOM/Golden AMIs not supported for K8s 1.32+)

## Configuration

This example creates:
- 2 node groups (ON_DEMAND and SPOT)
- Bottlerocket x86_64 AMIs (AWS-managed, automatically selected)
- Basic labeling and tainting for SPOT instances

## AMI Selection Behavior

- `ami_type = "BOTTLEROCKET_x86_64"` with `ami_id = null`
- AWS EKS automatically selects the latest compatible Bottlerocket AMI
- No manual AMI management or SSM parameter dependencies
- AMI version automatically aligns with cluster Kubernetes version

## For Kubernetes < 1.32

If you're using Kubernetes versions prior to 1.32, use `ami_type = "CUSTOM"` with `ami_id = null`. The module will automatically resolve the Golden AMI from SSM parameter `/tec/golden-ami/EKSAL2-${cluster_version}/ami-id`. See the `examples/multiple_nodegroups_per_cluster/` directory for an example node group using `"CUSTOM"` AMI type.
