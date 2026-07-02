# EKS Cluster Resources Building Block

> 🟢 **New to cvs EKS?** This is the **second** of two modules. Start with the **[Getting Started tutorial](https://github.com/cvs/terraform-aws-EKSCluster/blob/main/docs/tutorials/getting-started.md)** in terraform-aws-EKSCluster, which covers both workspaces end-to-end. If your TFC workspaces aren’t provisioned yet, begin at the [New TFC Project / IaC Pipeline guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline).

Deploys the **EKS data plane** for a cvs EKS cluster. This is the second of two Terraform workspaces required for a complete cluster — the first being [terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster), which creates the control plane.

This module reads the control plane outputs (cluster name, OIDC provider ARN, security group IDs, region) from the EKSCluster workspace automatically via Terraform Cloud's `tfe_outputs` data source. You do not copy values manually between workspaces.

See [Two-Workspace Architecture](https://github.com/cvs/terraform-aws-EKSCluster/blob/main/docs/explanation/two-workspace-architecture.md) for the full rationale.

---

## What This Module Creates

**Worker nodes**
- Managed node groups using [Bottlerocket OS](https://bottlerocket.dev/) — a minimal, security-hardened container OS
- On-Demand and/or Spot capacity, sized by t-shirt (`xsmall` → `xlarge`) or fully custom
- Support for GPU node groups (`BOTTLEROCKET_x86_64_NVIDIA`, `BOTTLEROCKET_ARM64_NVIDIA`)
- Per-AZ node group placement for EBS-attached workloads

**Kubernetes controllers** (all installed via Helm, all managed by this module)
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/) — ALB ingress
- [Cluster Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/cluster-autoscaler) — automatic node scaling
- [External DNS](https://github.com/kubernetes-sigs/external-dns) — automatic Route 53 record management
- [VPC CNI](https://github.com/aws/amazon-vpc-cni-k8s) — native VPC networking for pods

**Storage CSI drivers** (optional, disabled by default)
- **EBS CSI** — `cvs-gp3-encrypted` StorageClass, ReadWriteOnce (enabled by default)
- **EFS CSI** — `cvs-efs` StorageClass, ReadWriteMany (`enable_efs_csi_driver = true`)
- **S3 Mountpoint CSI** — mount S3 buckets as pod volumes (`enable_s3_csi_driver = true`)
- **Secrets Store CSI** — inject Secrets Manager secrets as files or env vars (`enable_secrets_store_aws_provider = true`)

**Monitoring agents**
- [Splunk OpenTelemetry Collector](https://github.com/signalfx/splunk-otel-collector-chart) — Kubernetes events, objects, and metrics
- [Wiz](https://www.wiz.io/) — cloud security runtime sensor and vulnerability scanning

**Application infrastructure**
- Kubernetes namespaces for your workloads (the `default` namespace must not be used — CIS/cvs hardening standard)
- RBAC for application team access
- GitHub Actions OIDC IAM role per repository listed in `app_repositories` — keyless AWS authentication from CI/CD
- Works alongside [terraform-aws-ElasticContainerRegistry](https://github.com/cvs/terraform-aws-ElasticContainerRegistry) for ECR-based image delivery to EKS (no `imagePullSecrets` required)

---

## Prerequisites

1. EKS control plane deployed via [terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster) with at least one successful apply
2. Terraform Cloud workspace created for the data plane (typically `<app>-<env>-EKS-Resources`)
3. Splunk and Wiz variable sets configured on the workspace (injected automatically by the workspace provisioner)

---

## Quick Start

Copy `examples/basic/` into your IaC repository, set `tf_cluster_workspace` to your control plane workspace name, and apply:

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 5.0"

  tf_cluster_workspace    = "myapp-dev-Resources"   # EKSCluster workspace name
  tf_cluster_organization = "cvs"

  size       = "medium"                  # xsmall | small | medium | large | xlarge
  namespaces = ["frontend", "backend"]
  hosted_zone = "ent.example.com"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects
  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  shared_tags = local.shared_tags
}
```

---

## Examples

### Terraform configurations (`examples/`)

| Example | Description |
|---------|-------------|
| [`basic/`](examples/basic/) | Standard two-node-group cluster (ON_DEMAND + Spot, Bottlerocket). **Start here.** |
| [`cluster_upgrade/`](examples/cluster_upgrade/) | Node group configuration for a rolling Kubernetes version upgrade using Bottlerocket latest AMI |
| [`multiple_nodegroups_per_cluster/`](examples/multiple_nodegroups_per_cluster/) | GPU node groups, ARM64, multiple AMI types (Bottlerocket, CUSTOM AL2) in a single cluster |
| [`multiple_clusters_per_workspace/`](examples/multiple_clusters_per_workspace/) | Two EKS clusters managed from a single Terraform Cloud workspace |
| [`az-selection/`](examples/az-selection/) | Node groups pinned to specific Availability Zones (required when using EBS volumes) |
| [`efs-csi-driver/`](examples/efs-csi-driver/) | Enable EFS CSI driver + provision an EFS file system using [terraform-aws-EFS](https://github.com/cvs/terraform-aws-EFS) |
| [`s3-csi-driver/`](examples/s3-csi-driver/) | Enable S3 Mountpoint CSI driver + provision an S3 bucket using [terraform-aws-S3](https://github.com/cvs/terraform-aws-S3) |

### Kubernetes manifests and application demos (`demo-app/`)

Ready-to-apply manifests demonstrating each storage driver and a complete application deployment. Apply via CI/CD pipeline — PersistentVolumes are cluster-scoped and require elevated permissions.

| Demo | Description |
|------|-------------|
| [`demo-app/manifest/`](demo-app/manifest/) | 2048 game — Deployment, Service, and ALB Ingress using `external-dns` |
| [`demo-app/efs/`](demo-app/efs/) | EFS PersistentVolume + PersistentVolumeClaim + two pods sharing the same volume (ReadWriteMany) |
| [`demo-app/s3/`](demo-app/s3/) | S3 Mountpoint PersistentVolume + PersistentVolumeClaim + pod writing files to S3 |
| [`demo-app/secrets-manager/`](demo-app/secrets-manager/) | Secrets Store CSI Driver — inject Secrets Manager secrets as env vars into an nginx pod |
| [`demo-app/CICD/`](demo-app/CICD/) | Reference GitHub Actions workflow for deploying to EKS using OIDC (no stored credentials) |

---

## How-To Guides

| Guide | Description |
|-------|-------------|
| [Set up cluster access](docs/how-to/setup-cluster-access.md) | kubectl, AWS CLI SSO, kubeconfig |
| [Request DevOps resources](docs/how-to/request-devops-resources.md) | GitHub repo, JFrog Artifactory, self-hosted runner |
| [Deploy your first application](docs/how-to/deploy-first-application.md) | Deployment, Service, ALB Ingress, EBS storage |
| [Expose services with ALB](docs/how-to/expose-services-with-alb.md) | ALB, ACM certificates, external-dns, internal vs external |
| [CI/CD with GitHub Actions](docs/how-to/cicd-github-actions.md) | Deploy via OIDC, JFrog Artifactory, self-hosted runners; when to use `app_repositories` vs [terraform-aws-GitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern) |
| [Access AWS from pods (IRSA)](docs/how-to/irsa-aws-access.md) | Annotate service accounts, verify IAM role assumption |
| [Persistent storage](docs/how-to/persistent-storage.md) | EBS, EFS, S3, Secrets Manager — when to use each |
| [AZ selection](docs/explanation/availability-zone-selection.md) | Pin node groups to specific AZs |

---

## Node Group Sizing

**T-shirt sizing** (set `size`, leave `size_override = false`):

| Size | Desired | Min | Max | Typical use |
|------|---------|-----|-----|-------------|
| `xsmall` | 1 | 1 | 2 | Dev/sandbox |
| `small` | 2 | 1 | 4 | Small dev/test workloads |
| `medium` | 4 | 2 | 8 | Standard workloads |
| `large` | 6 | 3 | 12 | High-availability production |
| `xlarge` | 10 | 5 | 20 | Large-scale production |

**Custom node groups** (set `size_override = true`, define `node_groups_config`):
Use when you need multiple node groups, GPU instances, AZ pinning, Spot/On-Demand mix, or specific instance types. See `examples/basic/` for a full annotated example.

---

## Storage Reference

| Storage | StorageClass | Access Mode | Enabled by default | Terraform example |
|---------|-------------|-------------|-------------------|------------------|
| EBS gp3 (encrypted) | `cvs-gp3-encrypted` | ReadWriteOnce | ✅ | built-in |
| EFS | `cvs-efs` | ReadWriteMany | ❌ | `examples/efs-csi-driver/` |
| S3 Mountpoint | — (static) | ReadWriteMany | ❌ | `examples/s3-csi-driver/` |
| Secrets Manager | — (CSI volume) | ReadOnly | ❌ | `demo-app/secrets-manager/` |

## Reference

- [cvs EKS Service Standard (TPMS-00984)](docs/reference/cvs-eks-standard.md) — mandatory build and security requirements

## Architectural Decisions

- [ADR-000: Alignment with cvs EKS Standard](docs/ADRs/ADR-000-alignment-with-cvs-eks-standard.md)
- [ADR index](docs/ADRs/README.md)

---

## Standards and Compliance

- [cvs Cloud Service Standards](https://cvs.atlassian.net/wiki/spaces/CCE/pages/1765343338/Standards+By+Service)
- [AWS Services Naming Conventions](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions)
- [AWS Tagging Standard](https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3)
- CIS Kubernetes Benchmark — `default` namespace must not be used for workloads
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions for cvs EKS and Terraform modules
- [cvs EKS User Guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide)
- [AWS EKS documentation](https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html)
- [Kubernetes documentation](https://kubernetes.io/docs/home/)
