# EKSClusterResources Documentation

This directory contains documentation for the [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) Building Block — the EKS data plane module that deploys worker nodes, Kubernetes controllers, monitoring agents, and application namespaces.

For deploying the EKS control plane first, see [terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster) and its [getting started tutorial](https://github.com/cvs/terraform-aws-EKSCluster/blob/main/docs/tutorials/getting-started.md).

---

## How-To Guides

Step-by-step instructions for specific tasks once the cluster is running.

| Guide | Description |
|-------|-------------|
| [Set Up Cluster Access](how-to/setup-cluster-access.md) | Install kubectl, configure AWS CLI SSO, generate kubeconfig |
| [Request DevOps Resources](how-to/request-devops-resources.md) | Self-service GitHub repo, JFrog Artifactory, self-hosted runner access |
| [Deploy Your First Application](how-to/deploy-first-application.md) | Deploy a containerised app with ingress and persistent storage |
| [Expose Services with ALB](how-to/expose-services-with-alb.md) | ALB ingress, ACM certificates, external-dns, internal vs external |
| [CI/CD with GitHub Actions](how-to/cicd-github-actions.md) | Deploy from GitHub Actions using OIDC — no stored credentials |
| [Access AWS Resources from Pods (IRSA)](how-to/irsa-aws-access.md) | Grant pods IAM permissions without storing credentials |
| [Persistent Storage](how-to/persistent-storage.md) | EBS volumes, EFS, S3 Mountpoint, Secrets Manager |
| [Troubleshoot Network Connectivity](how-to/troubleshoot-network-connectivity.md) | Hop-by-hop diagnosis for ALB and NLB services, including the tec-sec-sec-prd firewall path |
| [Troubleshoot Pod Health](how-to/troubleshoot-pod-health.md) | Pending, CrashLoopBackOff, OOMKilled, probe failures, application errors |

## Explanation

Conceptual background for understanding the architecture.

| Document | Description |
|----------|-------------|
| [Network Topology](explanation/network-topology.md) | Full traffic path for internal and external services, including the tec-sec-sec-prd account and Palo Alto firewall |
| [AZ Selection](explanation/availability-zone-selection.md) | How to pin node groups to specific Availability Zones |

## Examples

The `examples/` directory contains runnable configurations that double as documentation:

| Example | Description |
|---------|-------------|
| [basic/](../examples/basic/) | Standard two-node-group cluster (ON_DEMAND + SPOT) |
| [az-selection/](../examples/az-selection/) | Node groups pinned to specific AZs |
| [efs-csi-driver/](../examples/efs-csi-driver/) | ReadWriteMany EFS volumes |
| [s3-csi-driver/](../examples/s3-csi-driver/) | S3 Mountpoint storage |
| [multiple_clusters_per_workspace/](../examples/multiple_clusters_per_workspace/) | Multiple EKS clusters in one TFC workspace |
| [multiple_nodegroups_per_cluster/](../examples/multiple_nodegroups_per_cluster/) | Multiple node groups per cluster |

## External References

- [cvs EKS User Guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide) — kubectl setup, namespace guidance, CI/CD, IRSA walkthrough
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions for cvs Terraform modules and EKS
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/) — annotation reference, NLB/ALB guides
- [AWS EKS documentation](https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html)
- [Kubernetes documentation](https://kubernetes.io/docs/home/)
