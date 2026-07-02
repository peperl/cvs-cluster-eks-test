<!-- BEGIN_TF_DOCS -->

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

# Examples

## Basic usage

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64" # AWS-managed Bottlerocket AMI (required for K8s 1.32+)
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_id"                   = null
      "node_group_name_override" = "Example-My-Custom-Node-Group-Name" # Optional
      "ami_type"                 = "BOTTLEROCKET_x86_64"               # AWS-managed Bottlerocket AMI (required for K8s 1.32+)
      "capacity_type"            = "SPOT"
      "desired_size"             = 2
      "disk_size"                = 50
      "instance_types"           = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"             = 3
      "minimum_size"             = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "cluster1"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

# Example values for variables - adjust as needed
# See AWS Tagging Standard v3.3: https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3

primary_region = "us-east-1"

shared_tags = {
  # Standard & Metadata
  "version"        = "2022-03-30" // Always "2022-03-30" for v3.x
  "environment-id" = "dev"        // dev, test, prod, deploy, dep, inn

  # Application Identity (from LeanIX)
  "apms-id"            = "APMS-12345"                 // APMS-XXXXX or TPMS-XXXXX (5-6 digits)
  "application-name"   = "My LeanIX Application Name" // From LeanIX "Name" field
  "application-owner"  = "name.surname@cvs.com"    // From LeanIX "Application Manager"
  "it-technical-owner" = "name.surname@cvs.com"    // From LeanIX "Subject Matter Expert"

  # ServiceNow / CMDB
  "service-ci-id" = "BSN1234567" // BSN1234567 or SNSVC1234567 (exactly 7 digits)

  # Operational (Service-Specific)
  "asec-tier"         = "at"     // wt, at, dt - Required for ELB, EC2, RDS
  "recovery-tier"     = "Tier 4" // Tier 1-4 - Required for EC2, RDS, EFS, FSx
  "ops-exclude-patch" = "S1"     // S1-S6 or RITM# - Required for EC2

  # Multi-Tenancy (Conditional)
  "is-multi-tenant" = "false" // True/False - Required only if multi-tenant (RDS, EC2)

  # ============================================================================
  # Custom/User-Defined Tags (Optional)
  # ============================================================================
  # You may add custom tags alongside standard tags. These are preserved
  # (after sanitization) and passed through to all resources.
  #
  # Processing:
  #   - Custom tags are SANITIZED (AWS-invalid characters removed)
  #   - Custom tags are PRESERVED as-is (not normalized like standard tags)
  #   - Custom tags are included in final tag set alongside standard tags
  #
  # AWS Tag API Constraints:
  #   - Allowed characters: Unicode letters, digits, whitespace, _ . / = + - : @
  #   - Invalid characters (removed during sanitization): ()[]{}&|^~<>*?!`;,"'
  #   - Tag keys: 1-128 characters, cannot start with "aws:"
  #   - Tag values: 0-256 characters
  #
  # Examples of custom tags (uncomment and adjust as needed):
  # "team-lead"           = "John Doe"                    // Team lead name
  # "cost-center"         = "Engineering"                 // Cost allocation
  # "project-code"        = "PROJ-2024"                   // Project identifier
  # "deployment-version"  = "v1.2.3"                       // Application version
  # "on-call-contact"     = "team-eng@cvs.com"          // On-call email
  #
  # Note: Custom tags with invalid characters will be sanitized:
  #   Input:  "team-lead" = "John Doe (Manager)"
  #   Output: "team-lead" = "John Doe Manager"  (parentheses removed)
}

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## Enable Prefix Delegation

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  # Enable prefix delegation
  enable_prefix_delegation = true

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge", "m6i.xlarge"]
      "labels" = {
        pod-density = "high"
      }
      "maximum_size" = 5
      "minimum_size" = 2
    }
  }

  hosted_zone = "ent.example.com"
  namespaces  = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "cluster1"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

primary_region = "us-east-1"

shared_tags = {
  "version"            = "2022-03-30"
  "environment-id"     = "dev"
  "apms-id"            = "APMS-12345"
  "application-name"   = "EKS Prefix Delegation Example"
  "application-owner"  = "name.surname@cvs.com"
  "it-technical-owner" = "name.surname@cvs.com"
  "service-ci-id"      = "BSN1234567"
  "asec-tier"          = "at"
  "recovery-tier"      = "Tier 4"
  "ops-exclude-patch"  = "S1"
  "is-multi-tenant"    = "false"
}

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = "A map of the AWS resource tags to apply to all AWS resources."
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = "The name of the Terraform Enterprise Workspace."
}
```

## Cluster upgrade

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  namespaces = [
    "app"
  ]

  app_repositories = [
    "Name-of-app-repository"
  ]

  size_override = true

  // AMI ID could be contraindication to upgrade of nodegroup k8s version, so we set it to null. In this case, the module will use the latest AMI from SSM parameters of type BOTTLEROCKET.
  // Use parameter k8s_version_override if you wish to override the EKS version.
  node_groups_config = {
    "0" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "instance_types" = ["m5.8xlarge"]
      "disk_size"      = 500
      "desired_size"   = 1
      "minimum_size"   = 1
      "maximum_size"   = 1
    }
  }

  hosted_zone = "ent.example.com"

  tf_cluster_workspace    = "Name-of-terraform-workspace"
  tf_cluster_organization = "cvs"
  tf_cluster_id           = "eks-cluster"

  # Splunk Tokens must be configured via Variables Sets in the Workspace
  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  # WIZ Tokens must be configured via Variables Sets in the Workspace
  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

# Splunk HEC Tokens, Wiz Tokens, and SecTools integrations are configured as Variable Sets
# See variables.tf for declarations

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

# Example values for variables - adjust as needed
# See AWS Tagging Standard v3.3: https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3

primary_region = "us-east-1"

shared_tags = {
  # Standard & Metadata
  "version"        = "2022-03-30" // Always "2022-03-30" for v3.x
  "environment-id" = "dev"        // dev, test, prod, deploy, dep, inn

  # Application Identity (from LeanIX)
  "apms-id"            = "APMS-12345"                 // APMS-XXXXX or TPMS-XXXXX (5-6 digits)
  "application-name"   = "My LeanIX Application Name" // From LeanIX "Name" field
  "application-owner"  = "name.surname@cvs.com"    // From LeanIX "Application Manager"
  "it-technical-owner" = "name.surname@cvs.com"    // From LeanIX "Subject Matter Expert"

  # ServiceNow / CMDB
  "service-ci-id" = "BSN1234567" // BSN1234567 or SNSVC1234567 (exactly 7 digits)

  # Operational (Service-Specific)
  "asec-tier"         = "at"     // wt, at, dt - Required for ELB, EC2, RDS
  "recovery-tier"     = "Tier 4" // Tier 1-4 - Required for EC2, RDS, EFS, FSx
  "ops-exclude-patch" = "S1"     // S1-S6 or RITM# - Required for EC2

  # Multi-Tenancy (Conditional)
  "is-multi-tenant" = "false" // True/False - Required only if multi-tenant (RDS, EC2)

  # ============================================================================
  # Custom/User-Defined Tags (Optional)
  # ============================================================================
  # You may add custom tags alongside standard tags. These are preserved
  # (after sanitization) and passed through to all resources.
  #
  # Processing:
  #   - Custom tags are SANITIZED (AWS-invalid characters removed)
  #   - Custom tags are PRESERVED as-is (not normalized like standard tags)
  #   - Custom tags are included in final tag set alongside standard tags
  #
  # AWS Tag API Constraints:
  #   - Allowed characters: Unicode letters, digits, whitespace, _ . / = + - : @
  #   - Invalid characters (removed during sanitization): ()[]{}&|^~<>*?!`;,"'
  #   - Tag keys: 1-128 characters, cannot start with "aws:"
  #   - Tag values: 0-256 characters
  #
  # Examples of custom tags (uncomment and adjust as needed):
  # "team-lead"           = "John Doe"                    // Team lead name
  # "cost-center"         = "Engineering"                 // Cost allocation
  # "project-code"        = "PROJ-2024"                   // Project identifier
  # "deployment-version"  = "v1.2.3"                       // Application version
  # "on-call-contact"     = "team-eng@cvs.com"          // On-call email
  #
  # Note: Custom tags with invalid characters will be sanitized:
  #   Input:  "team-lead" = "John Doe (Manager)"
  #   Output: "team-lead" = "John Doe Manager"  (parentheses removed)
}

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## EFS CSI driver

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "EKSCluster-Only"
  tf_cluster_organization = "cvs"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  enable_efs_csi_driver = true

  shared_tags = local.shared_tags
}

# Splunk HEC Tokens, Wiz Tokens, and SecTools integrations are configured as Variable Sets
# See variables.tf for declarations

locals {
  # The EFS CSI driver requires a security group that allows NFS inbound traffic
  # (port 2049) from the EKS worker nodes. The easiest way to achieve this is to
  # use the node security group created by the EKSCluster building block — it is
  # available as the `node_security_group_id` output of your control plane workspace.
  #
  # Read the node security group ID from the EKSCluster TFC workspace outputs:
  #
  #   data "tfe_outputs" "eks_cluster" {
  #     organization = "cvs"
  #     workspace    = "myapp-dev-Resources"  # your EKSCluster workspace
  #   }
  #   node_sg_id = data.tfe_outputs.eks_cluster.values.clusters["cluster1"].node_security_group_id
  #
  # For simplicity this example uses a placeholder — replace with the real value.
  # See: https://github.com/cvs/terraform-aws-EKSCluster#output_node_security_group_id
  vpc_security_group_ids = ["sg-0123456789abcdefg"] # replace with node_security_group_id from EKSCluster outputs
  # Note: shared_tags is defined in shared-tags.tf
}

module "efs" {
  source  = "app.terraform.io/cvs/EFS/aws"
  version = "v2.0.0"

  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  source_security_group_ids = [
    for sg_id in local.vpc_security_group_ids : {
      source_security_group_id = sg_id
    }
  ]

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## S3 CSI driver

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "EKSCluster-Only"
  tf_cluster_organization = "cvs"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  enable_s3_csi_driver = true

  shared_tags = local.shared_tags
}

# Note: shared_tags is defined in shared-tags.tf

# This S3 bucket is created using the cvs S3 building block.
# The bucket `id` output (bucket name) is what you need for the Kubernetes
# PersistentVolume manifest (demo-app/s3/pv.yaml → volumeAttributes.bucketName).
#
# If you are using a workspace output to pass the bucket name to the data plane,
# add an output here:
#
#   output "s3_bucket_name" {
#     value = module.aws_s3_bucket.id
#   }
#
# Then in the PV manifest set: bucketName: <value of that output>
# See: https://github.com/cvs/terraform-aws-S3

module "aws_s3_bucket" {
  source  = "app.terraform.io/cvs/S3/aws"
  version = "~> 4.0"

  purpose = "testbucket" # Purpose of the bucket. It will be part of the bucket name

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## Availability Zone selection

```hcl
// ============================================================================
// EKS Cluster Resources with Availability Zone Selection
// ============================================================================
//
// This example demonstrates how to use the availability_zone parameter
// to place EKS node groups in a specific availability zone.
//
// Key Features:
//   - Node group "01": Placed in us-east-1a (ON_DEMAND)
//   - Node group "02": Placed in us-east-1b (SPOT)
//   - Node group "03": No AZ specified (uses all available subnets)
//
// Use Cases:
//   - Cost optimization: Place nodes in specific AZs with lower costs
//   - Compliance: Ensure nodes run in specific AZs for regulatory requirements
//   - Performance: Optimize for latency by placing nodes closer to other resources
//   - Testing: Validate AZ-specific configurations
//
// ============================================================================

module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      // Node group placed in specific AZ: us-east-1a
      availability_zone = "us-east-1a"
      ami_id            = null
      ami_type          = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type     = "ON_DEMAND"
      desired_size      = 2
      disk_size         = 50
      instance_types    = ["m5.xlarge"]
      labels = {
        tier    = "cache"
        release = "stable"
        az      = "us-east-1a"
      }
      maximum_size         = 3
      minimum_size         = 2
      single_az_node_group = true // Note: availability_zone already filters to single AZ
    },
    "02" = {
      // Node group placed in specific AZ: us-east-1b
      availability_zone    = "us-east-1b"
      ami_id               = null
      ami_type             = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type        = "SPOT"
      desired_size         = 2
      disk_size            = 50
      instance_types       = ["m4.xlarge"]
      maximum_size         = 3
      minimum_size         = 2
      single_az_node_group = true
      taints = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
      labels = {
        tier = "compute"
        az   = "us-east-1b"
      }
    },
    "03" = {
      // Node group without AZ specification (uses all available subnets)
      ami_id               = null
      ami_type             = "CUSTOM" // Picks AMI from SSM: /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id (K8s < 1.32 only)
      capacity_type        = "ON_DEMAND"
      desired_size         = 1
      disk_size            = 50
      instance_types       = ["m5.large"]
      maximum_size         = 2
      minimum_size         = 1
      single_az_node_group = true
      // availability_zone is not specified - will use all subnets
      labels = {
        tier = "general"
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = var.tf_cluster_workspace
  tf_cluster_organization = var.tf_cluster_organization
  tf_cluster_id           = var.tf_cluster_id

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}
variable "tf_cluster_workspace" {
  type        = string
  description = "The name of the Terraform Workspace which built the EKS Cluster."
}

variable "tf_cluster_organization" {
  type        = string
  description = "The name of the Terraform Organization which contains the EKS Cluster workspace."
}

variable "tf_cluster_id" {
  type        = string
  description = "The ID of the cluster in the EKSCluster workspace outputs map."
  default     = "cluster1"
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

# Example values for variables - adjust as needed
# See AWS Tagging Standard v3.3: https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3

primary_region = "us-east-1"

shared_tags = {
  # Standard & Metadata
  "version"        = "2022-03-30" // Always "2022-03-30" for v3.x
  "environment-id" = "dev"        // dev, test, prod, deploy, dep, inn

  # Application Identity (from LeanIX)
  "apms-id"            = "APMS-12345"                 // APMS-XXXXX or TPMS-XXXXX (5-6 digits)
  "application-name"   = "My LeanIX Application Name" // From LeanIX "Name" field
  "application-owner"  = "name.surname@cvs.com"    // From LeanIX "Application Manager"
  "it-technical-owner" = "name.surname@cvs.com"    // From LeanIX "Subject Matter Expert"

  # ServiceNow / CMDB
  "service-ci-id" = "BSN1234567" // BSN1234567 or SNSVC1234567 (exactly 7 digits)

  # Operational (Service-Specific)
  "asec-tier"         = "at"     // wt, at, dt - Required for ELB, EC2, RDS
  "recovery-tier"     = "Tier 4" // Tier 1-4 - Required for EC2, RDS, EFS, FSx
  "ops-exclude-patch" = "S1"     // S1-S6 or RITM# - Required for EC2

  # Multi-Tenancy (Conditional)
  "is-multi-tenant" = "false" // True/False - Required only if multi-tenant (RDS, EC2)

  # ============================================================================
  # Custom/User-Defined Tags (Optional)
  # ============================================================================
  # You may add custom tags alongside standard tags. These are preserved
  # (after sanitization) and passed through to all resources.
  #
  # Processing:
  #   - Custom tags are SANITIZED (AWS-invalid characters removed)
  #   - Custom tags are PRESERVED as-is (not normalized like standard tags)
  #   - Custom tags are included in final tag set alongside standard tags
  #
  # AWS Tag API Constraints:
  #   - Allowed characters: Unicode letters, digits, whitespace, _ . / = + - : @
  #   - Invalid characters (removed during sanitization): ()[]{}&|^~<>*?!`;,"'
  #   - Tag keys: 1-128 characters, cannot start with "aws:"
  #   - Tag values: 0-256 characters
  #
  # Examples of custom tags (uncomment and adjust as needed):
  # "team-lead"           = "John Doe"                    // Team lead name
  # "cost-center"         = "Engineering"                 // Cost allocation
  # "project-code"        = "PROJ-2024"                   // Project identifier
  # "deployment-version"  = "v1.2.3"                       // Application version
  # "on-call-contact"     = "team-eng@cvs.com"          // On-call email
  #
  # Note: Custom tags with invalid characters will be sanitized:
  #   Input:  "team-lead" = "John Doe (Manager)"
  #   Output: "team-lead" = "John Doe Manager"  (parentheses removed)
}

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## Multiple clusters per workspace

```hcl
#### Multiple Clusters per Workspace Example ####

### Note: You have to reference the output variable defined in the Control Plane module.
### Example of the output variable in the Control Plane module (cvs/terraform-aws-EKSCluster):
#output "clusters" {
#  value = {
#    cluster1 = {...}
#    cluster2 = {...}
#    cluster3 = {...}
#    clusterN = {...}
#  }

# So the tf_cluster_id in the node_group_config should be the same as the cluster name in the Control Plane module output for each cluster deployed in the single workspace.
# Example:
#  tf_cluster_id = "cluster1"
#  tf_cluster_id = "cluster2"
#  tf_cluster_id = "cluster3"
#  tf_cluster_id = "clusterN"

#### The following example demonstrates how to create multiple EKS clusters in a single workspace.
### Cluster 1

module "eks-cluster-resources1" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # tf_cluster_id is reference for the workspace output variable defined in the Control Plane module. Check Notes at the top of the file.
  tf_cluster_id = "cluster1"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

### Cluster 2

module "eks-cluster-resources2" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # tf_cluster_id is reference for the workspace output variable defined in the Control Plane module. Check Notes at the top of the file.
  tf_cluster_id = "cluster2"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

### Cluster 3

module "eks-cluster-resources3" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # tf_cluster_id is reference for the workspace output variable defined in the Control Plane module. Check Notes at the top of the file.
  tf_cluster_id = "cluster3"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}


### Cluster 4

module "eks-cluster-resources4" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    "01" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    "02" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # tf_cluster_id is reference for the workspace output variable defined in the Control Plane module. Check Notes at the top of the file.
  tf_cluster_id = "cluster4"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

# Example values for variables - adjust as needed
# See AWS Tagging Standard v3.3: https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3

primary_region = "us-east-1"

shared_tags = {
  # Standard & Metadata
  "version"        = "2022-03-30" // Always "2022-03-30" for v3.x
  "environment-id" = "dev"        // dev, test, prod, deploy, dep, inn

  # Application Identity (from LeanIX)
  "apms-id"            = "APMS-12345"                 // APMS-XXXXX or TPMS-XXXXX (5-6 digits)
  "application-name"   = "My LeanIX Application Name" // From LeanIX "Name" field
  "application-owner"  = "name.surname@cvs.com"    // From LeanIX "Application Manager"
  "it-technical-owner" = "name.surname@cvs.com"    // From LeanIX "Subject Matter Expert"

  # ServiceNow / CMDB
  "service-ci-id" = "BSN1234567" // BSN1234567 or SNSVC1234567 (exactly 7 digits)

  # Operational (Service-Specific)
  "asec-tier"         = "at"     // wt, at, dt - Required for ELB, EC2, RDS
  "recovery-tier"     = "Tier 4" // Tier 1-4 - Required for EC2, RDS, EFS, FSx
  "ops-exclude-patch" = "S1"     // S1-S6 or RITM# - Required for EC2

  # Multi-Tenancy (Conditional)
  "is-multi-tenant" = "false" // True/False - Required only if multi-tenant (RDS, EC2)

  # ============================================================================
  # Custom/User-Defined Tags (Optional)
  # ============================================================================
  # You may add custom tags alongside standard tags. These are preserved
  # (after sanitization) and passed through to all resources.
  #
  # Processing:
  #   - Custom tags are SANITIZED (AWS-invalid characters removed)
  #   - Custom tags are PRESERVED as-is (not normalized like standard tags)
  #   - Custom tags are included in final tag set alongside standard tags
  #
  # AWS Tag API Constraints:
  #   - Allowed characters: Unicode letters, digits, whitespace, _ . / = + - : @
  #   - Invalid characters (removed during sanitization): ()[]{}&|^~<>*?!`;,"'
  #   - Tag keys: 1-128 characters, cannot start with "aws:"
  #   - Tag values: 0-256 characters
  #
  # Examples of custom tags (uncomment and adjust as needed):
  # "team-lead"           = "John Doe"                    // Team lead name
  # "cost-center"         = "Engineering"                 // Cost allocation
  # "project-code"        = "PROJ-2024"                   // Project identifier
  # "deployment-version"  = "v1.2.3"                       // Application version
  # "on-call-contact"     = "team-eng@cvs.com"          // On-call email
  #
  # Note: Custom tags with invalid characters will be sanitized:
  #   Input:  "team-lead" = "John Doe (Manager)"
  #   Output: "team-lead" = "John Doe Manager"  (parentheses removed)
}

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## Multiple node groups per cluster

```hcl
### Node Group Configuration ###
# Each cluster could be configured with a different set of node groups.
# Following node group AMI types are supported:
# - BOTTLEROCKET_x86_64
# - BOTTLEROCKET_x86_64_NVIDIA
# - BOTTLEROCKET_ARM64
# - BOTTLEROCKET_ARM64_NVIDIA
# - CUSTOM

module "eks-cluster-resources1" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 8.1.0" // NOTE: You _must_ ensure version updates + consistency across all your environments. Refer to https://cvs.atlassian.net/wiki/x/rwRWXgE for best practices

  size_override = true
  node_groups_config = {
    ### Standard Golden AMI Node Group ###
    "01" = {
      "ami_id"         = null
      "ami_type"       = "CUSTOM" # This will pick the latest AMI from SSM parameters - /tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m5.xlarge"]
      "labels" = {
        tier    = "cache"
        release = "stable"
      }
      "maximum_size"             = 3
      "minimum_size"             = 2
      "single_az_node_group"     = true
      "node_group_name_override" = null
    },
    ### Bottlerocket Node Group - Standard On-Demand - Suitable for the most use cases ###
    "02" = {
      "ami_id"                   = null
      "node_group_name_override" = "Example-My-Custom-Node-Group-Name" # Optional
      "ami_type"                 = "BOTTLEROCKET_x86_64"               # BOTTLEROCKET_x86_64, BOTTLEROCKET_ARM64
      "capacity_type"            = "ON_DEMAND"
      "desired_size"             = 2
      "disk_size"                = 50
      "instance_types"           = ["m5.xlarge"] # For ARM64, use ["m6g.xlarge", "m6gd.xlarge"] or other ARM64 instance types
      "labels" = {
        bottlerocket = "true"
        tier         = "cache"
        release      = "stable"
      }
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
    },
    ### Bottlerocket GPU Optimized node group example - Standard On-Demand ###
    "03" = {
      "ami_id"         = null
      "ami_type"       = "BOTTLEROCKET_x86_64_NVIDIA" # BOTTLEROCKET_x86_64_NVIDIA, BOTTLEROCKET_ARM64_NVIDIA
      "capacity_type"  = "ON_DEMAND"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["g4dn.xlarge", "g4dn.2xlarge"] # For ARM64 NVIDIA, use ["g5g.xlarge", "g5g.2xlarge"] or other ARM64 instance types
      "labels" = {
        "bottlerocket"           = "true"
        "nvidia.com/gpu.present" = "true"
      }
      "maximum_size" = 3
      "minimum_size" = 2
      "taints" = {
        gpu = {
          key    = "nvidia.com/gpu"
          value  = "present"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    },
    ### Standard AMI SPOT instance example
    "04" = {
      "ami_id"               = null
      "ami_type"             = "CUSTOM"
      "capacity_type"        = "SPOT"
      "desired_size"         = 2
      "disk_size"            = 50
      "instance_types"       = ["m5.xlarge"]
      "maximum_size"         = 3
      "minimum_size"         = 2
      "single_az_node_group" = true
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    },
    ### Bottlerocket SPOT instance example ###
    "05" = {
      "ami_type"       = "BOTTLEROCKET_x86_64"
      "capacity_type"  = "SPOT"
      "desired_size"   = 2
      "disk_size"      = 50
      "instance_types" = ["m4.xlarge", "m5.xlarge", "m5a.xlarge", "m5ad.xlarge", "m5d.xlarge", "m5dn.xlarge", "m5n.xlarge", "m5zn.xlarge", "m6i.xlarge"]
      "maximum_size"   = 3
      "minimum_size"   = 2
      "taints" = {
        spot = {
          key    = "capacity_type"
          value  = "SPOT"
          effect = "PREFER_NO_SCHEDULE"
        }
      }
    }
  }

  hosted_zone = "ent.example.com"

  namespaces = ["frontend", "backend"]

  # If you are using AppDynamics, you can provide the AppDynamics token here
  # Otherwise, you can remove the appdynamics_token variable from the module
  appdynamics_token = var.appdynamics_token

  tf_cluster_workspace    = "Example-EKS-ControlPlane-Workspace"
  tf_cluster_organization = "cvs"
  # Cluster ID is named indentifier of the cluster referenced in output of the Control Plane module
  # Please check the output of the Control Plane module to get the correct cluster ID
  tf_cluster_id = "cluster1"

  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  # Vault AWS credentials for Ansible AAP
  vault_aws_access_credentials = data.vault_aws_access_credentials.creds

  # SecTools integrations (from Terraform Variable Set)
  app_secret                          = var.app_secret
  azure_client_id                     = var.azure_client_id
  azure_service_principal_certificate = var.azure_service_principal_certificate
  azure_tenant_id                     = var.azure_tenant_id
  azure_subscription_id               = var.azure_subscription_id

  shared_tags = local.shared_tags
}

// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}

variable "appdynamics_token" {
  type      = string
  sensitive = true
  nullable  = false
}

terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ⚠️  REQUIRED: Update the workspace name below before running terraform init.
      // Find your workspace name at: https://app.terraform.io/app/cvs/workspaces
      // Format: tec-<org_n1>-<org_n2>-<env>-<apms_id>-<purpose>
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}

// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// Route53 Shared Services Providers (for DNS and ACM Certificate management)
// ============================================================================
//
// These providers enable access to cvs's centralized DNS infrastructure
// managed in Shared Services accounts. Uncomment the provider(s) you need
// based on your use case.
//
// REQUIRED FOR:
//   - ACMCertificate building block (requires r53-TakedaIOSharedServices)
//   - Route53 building block (requires r53-TakedaIOSharedServices OR r53-TECSharedServices)
//
// DOCUMENTATION:
//   - Route53: https://github.com/cvs/terraform-aws-TakedaRoute53
//   - ACMCertificate: https://github.com/cvs/terraform-aws-TakedaACMCertificate
//
// ============================================================================

// ---- Public Route53 Access (cvs.IO Shared Services) ----
// REQUIRED for:
//   - ACMCertificate building block (for DNS validation records)
//   - Route53 public DNS records (cvs.io domain and other public hosted zones)
//
// Supported domains:
//   - cvs.io (primary public domain - Z0031164ROPVBYK5ZEO5)
//   - Other public hosted zones already created in cvs.IO Route53
//
// Account: cvs.IO Shared Services (755496014772)
// Vault Role: TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - ACMCertificate: Pass via providers = { aws.r53-TakedaIOSharedServices = aws.r53-TakedaIOSharedServices }
//   - Route53 public: Pass via providers = { aws = aws.r53-TakedaIOSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/blob/main/examples/public
// See: https://github.com/cvs/terraform-aws-TakedaACMCertificate/tree/main/examples/

// data "vault_aws_access_credentials" "TakedaIOSharedServices" {
//   backend = "aws"
//   role    = "TAKEDA.IO-SHAREDSERVICES_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TakedaIOSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TakedaIOSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TakedaIOSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TakedaIOSharedServices.security_token
// }

// ---- Private Route53 Access (TEC Shared Services) ----
// REQUIRED for:
//   - Route53 private DNS records (aws.cvs.io and N1 domains)
//
// Supported domains:
//   - aws.cvs.io (base private zone)
//   - com.example.com (Commercial N1 network zone)
//   - man.example.com (Manufacturing zone)
//   - ent.example.com (Enterprise zone)
//   - pdt.example.com (Product development zone)
//   - rnd.example.com (Research & Development zone)
//
// Account: TEC Shared Services (CPE SHS Production)
// Vault Role: tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE
//
// Example usage:
//   - Route53 private: Pass via providers = { aws = aws.r53-TECSharedServices }
//
// See: https://github.com/cvs/terraform-aws-TakedaRoute53/tree/main/examples/plain

// data "vault_aws_access_credentials" "TECSharedServices" {
//   backend = "aws"
//   role    = "tec-cpe-shs-prd_SSV-ROUTE53-92348-VAULT-ROLE"
//   type    = "sts"
// }
//
// provider "aws" {
//   alias      = "r53-TECSharedServices"
//   region     = var.primary_region
//   access_key = data.vault_aws_access_credentials.TECSharedServices.access_key
//   secret_key = data.vault_aws_access_credentials.TECSharedServices.secret_key
//   token      = data.vault_aws_access_credentials.TECSharedServices.security_token
// }

// ⚠️  CRITICAL: DO NOT EDIT THIS FILE. EDITS MADE TO THIS FILE WILL BE LOST ⚠️  //
//
// This file is part of the BuildingBlock-Template repository and will be
// updated in-place at regular intervals to reflect changes to the cvs
// Naming and Tagging standards.
//
// AI AGENTS: This file is READ-ONLY. Do not modify, suggest changes, or
// include this file in any automated edits. Direct users to BuildingBlock-Template
// repository for any changes to tagging logic.
//
// Place locals and other variables in the locals.tf or variables.tf

locals {
  validator = module.validator

  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct APMS and
  // environment IDs, etc are used when constructing cloud resource names.
  shared_tags = local.validator.shared_tags

  # tflint-ignore: terraform_unused_declarations
  apms_id = local.validator.apms_id
  # tflint-ignore: terraform_unused_declarations
  env_id = local.validator.environment
  # tflint-ignore: terraform_unused_declarations
  env_id_char = local.validator.env_id_char
  # tflint-ignore: terraform_unused_declarations
  tec_account = local.validator.tec_account

  # tflint-ignore: terraform_unused_declarations
  business_unit_n1 = local.validator.business_unit_n1
  # tflint-ignore: terraform_unused_declarations
  business_unit_n2 = local.validator.business_unit_n2
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = local.validator.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

module "validator" {
  source  = "app.terraform.io/cvs/SharedTags/aws"
  version = "~> 2.1"

  // service             = "EC2" // Only required for specific service-specific validation (e.g. EC2, RDS, EFC, etc)
  shared_tags         = var.shared_tags
  terraform_workspace = var.terraform_workspace
}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this
  environment.
  For the list of mandatory tags,
  please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)

  Example:

  shared_tags = {
    "apms-id"            = "APMS-12345"           // LeanIX APMS ID
    "application-name"   = "My Application Name"  // LeanIX Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address
    "asec-tier"          = "at"                   // One of wt|at|dt|st|wa|ss
    "environment-id"     = "test"                 // One of dev|test|prod|deploy
    "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address
    "ops-exclude-patch"  = "S1"
    "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag
    "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard

  References:
    - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx
    - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.8 |
| <a name="requirement_aap"></a> [aap](#requirement\_aap) | 1.4.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.11 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 3.0 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | ~> 2.35 |
| <a name="requirement_tfe"></a> [tfe](#requirement\_tfe) | ~> 0.55 |
| <a name="requirement_wiz"></a> [wiz](#requirement\_wiz) | ~> 1.8 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aap"></a> [aap](#provider\_aap) | 1.4.0 |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.48.0 |
| <a name="provider_tfe"></a> [tfe](#provider\_tfe) | 0.77.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_appdynamics-cluster-agent"></a> [appdynamics-cluster-agent](#module\_appdynamics-cluster-agent) | ./modules/monitoring/appdynamics-cluster-agent | n/a |
| <a name="module_aws-load-balancer-controller"></a> [aws-load-balancer-controller](#module\_aws-load-balancer-controller) | ./modules/aws-load-balancer-controller | n/a |
| <a name="module_cluster-autoscaler"></a> [cluster-autoscaler](#module\_cluster-autoscaler) | ./modules/cluster-autoscaler | n/a |
| <a name="module_csi-ebs-driver"></a> [csi-ebs-driver](#module\_csi-ebs-driver) | ./modules/csi-ebs-driver | n/a |
| <a name="module_csi-efs-driver"></a> [csi-efs-driver](#module\_csi-efs-driver) | ./modules/csi-efs-driver | n/a |
| <a name="module_external-dns"></a> [external-dns](#module\_external-dns) | ./modules/external-dns | n/a |
| <a name="module_metrics_server"></a> [metrics\_server](#module\_metrics\_server) | ./modules/monitoring/metrics-server | n/a |
| <a name="module_mountpoint-s3-csi-driver"></a> [mountpoint-s3-csi-driver](#module\_mountpoint-s3-csi-driver) | ./modules/mountpoint-s3-csi-driver | n/a |
| <a name="module_networking"></a> [networking](#module\_networking) | ./modules/networking | n/a |
| <a name="module_node-group"></a> [node-group](#module\_node-group) | ./modules/nodes | n/a |
| <a name="module_secrets-store-csi-driver-aws-provider"></a> [secrets-store-csi-driver-aws-provider](#module\_secrets-store-csi-driver-aws-provider) | ./modules/secrets-store-csi-driver-aws-provider | n/a |
| <a name="module_security"></a> [security](#module\_security) | ./modules/security | n/a |
| <a name="module_splunk-otel"></a> [splunk-otel](#module\_splunk-otel) | ./modules/monitoring/splunk-otel | n/a |
| <a name="module_validator"></a> [validator](#module\_validator) | app.terraform.io/cvs/SharedTags/aws | ~> 2.1 |
| <a name="module_vpc-cni"></a> [vpc-cni](#module\_vpc-cni) | ./modules/vpc-cni | n/a |
| <a name="module_wiz"></a> [wiz](#module\_wiz) | ./modules/monitoring/wiz | n/a |

## Resources

| Name | Type |
|------|------|
| [aap_host.eks](https://registry.terraform.io/providers/ansible/aap/1.4.0/docs/resources/host) | resource |
| [aap_job.run_arc](https://registry.terraform.io/providers/ansible/aap/1.4.0/docs/resources/job) | resource |
| [aws_eks_addon.coredns](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aap_inventory.production_inventory](https://registry.terraform.io/providers/ansible/aap/1.4.0/docs/data-sources/inventory) | data source |
| [aap_job_template.production_template](https://registry.terraform.io/providers/ansible/aap/1.4.0/docs/data-sources/job_template) | data source |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_eks_cluster.EKSCluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/eks_cluster) | data source |
| [aws_eks_cluster_auth.EKSCluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/eks_cluster_auth) | data source |
| [aws_kms_alias.ebs_key](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/kms_alias) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_subnets.eks_primary_subnets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets) | data source |
| [tfe_outputs.EKSCluster](https://registry.terraform.io/providers/hashicorp/tfe/latest/docs/data-sources/outputs) | data source |

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| <a name="input_ami_id"></a> [ami\_id](#input\_ami\_id) | AMI to use for nodes, if not using the default latest Bottlerocket. | `string` | `""` |
| <a name="input_ami_type"></a> [ami\_type](#input\_ami\_type) | The AMI type to use for the EKS nodes. Defaults to BOTTLEROCKET\_x86\_64. | `string` | `"BOTTLEROCKET_x86_64"` |
| <a name="input_app_repositories"></a> [app\_repositories](#input\_app\_repositories) | GitHub repository name(s) (within the cvs organisation) that deploy<br/>to this cluster via GitHub Actions OIDC authentication.<br/><br/>For each repository listed, an IAM role (`<CLUSTER_NAME>-GitHub-CD`) with a<br/>trust policy scoped to that repo's OIDC identity is created, enabling keyless<br/>AWS authentication from GitHub Actions workflows without storing credentials.<br/><br/>This covers EKS kubectl access only. If the workflow also needs custom AWS<br/>permissions (S3, ECR, cross-account, etc.), provision an additional role using<br/>terraform-aws-GitHubActionsIntegrationPattern alongside this module:<br/>https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern<br/><br/>As the cluster API endpoint is private, workflows must run on a<br/>self-hosted runner with network access to the cluster.<br/>See: docs/how-to/cicd-github-actions.md | `any` | `[]` |
| <a name="input_app_secret"></a> [app\_secret](#input\_app\_secret) | Application secret for Azure Arc and Defender deployment | `string` | n/a |
| <a name="input_appdynamics_token"></a> [appdynamics\_token](#input\_appdynamics\_token) | Token to identify the cluster within the AppDynamics solution | `string` | `null` |
| <a name="input_attach_cloudwatchagent_managedpolicy"></a> [attach\_cloudwatchagent\_managedpolicy](#input\_attach\_cloudwatchagent\_managedpolicy) | This should be set to `true` if there is a requirement to attach `CloudWatchAgentServerPolicy` managed IAM policy in the worker node IAM role. | `bool` | `false` |
| <a name="input_azure_arc_law_workspace"></a> [azure\_arc\_law\_workspace](#input\_azure\_arc\_law\_workspace) | Azure Log Analytics Workspace resource ID for Microsoft Defender | `string` | `"/subscriptions/aed06601-7b18-401c-bb4a-4628cf583c6e/resourcegroups/aztec-rg-ent-sec-prd-neu-001/providers/microsoft.operationalinsights/workspaces/aztec-log-ent-sec-prd-neu-001"` |
| <a name="input_azure_arc_location"></a> [azure\_arc\_location](#input\_azure\_arc\_location) | Azure region for Arc deployment | `string` | `"northeurope"` |
| <a name="input_azure_arc_resource_group"></a> [azure\_arc\_resource\_group](#input\_azure\_arc\_resource\_group) | Azure resource group for Arc-enabled EKS clusters | `string` | `"aztec-rg-ent-arc-eks-prd-neu-001"` |
| <a name="input_azure_client_id"></a> [azure\_client\_id](#input\_azure\_client\_id) | Azure service principal application ID for Arc and Defender deployment. Set via Terraform Variable Set. | `string` | n/a |
| <a name="input_azure_service_principal_certificate"></a> [azure\_service\_principal\_certificate](#input\_azure\_service\_principal\_certificate) | Azure service principal certificate encoded as a single-line base64 string. | `string` | n/a |
| <a name="input_azure_subscription_id"></a> [azure\_subscription\_id](#input\_azure\_subscription\_id) | Azure subscription ID for Arc deployment | `string` | n/a |
| <a name="input_azure_tenant_id"></a> [azure\_tenant\_id](#input\_azure\_tenant\_id) | Azure tenant ID (cvs Entra ID) | `string` | n/a |
| <a name="input_enable_cluster_autoscaler"></a> [enable\_cluster\_autoscaler](#input\_enable\_cluster\_autoscaler) | Flag to disable the cluster autoscaler module | `bool` | `true` |
| <a name="input_enable_efs_csi_driver"></a> [enable\_efs\_csi\_driver](#input\_enable\_efs\_csi\_driver) | Whether to enable EFS CSI Driver installation.<br/>EFS volumes have to be created outside of this building block.<br/>More information can be found in [examples](/examples/efs-csi-driver). | `bool` | `false` |
| <a name="input_enable_metrics_server"></a> [enable\_metrics\_server](#input\_enable\_metrics\_server) | Whether to install the [Metrics Server](https://docs.aws.amazon.com/eks/latest/userguide/metrics-server.html) chart. Upon enablement of AppDynamics this will be also installed | `bool` | `false` |
| <a name="input_enable_prefix_delegation"></a> [enable\_prefix\_delegation](#input\_enable\_prefix\_delegation) | Enable prefix delegation for improved pod density and IP efficiency on the AWS VPC CNI.<br/><br/>When enabled, the CNI plugin assigns /28 IP prefixes to instances instead of individual IPs.<br/>This allows significantly more pods per node and better network efficiency.<br/><br/>REQUIREMENTS:<br/>- Cluster must use EC2 instance types with AWS Nitro system (most modern instances).<br/>  Nitro instances include: t3/t3a, t4g, m5/m5a/m5n/m6i/m6a/m7i, c5/c5a/c6i, r5/r5a/r6i, <br/>  and newer generation types.<br/>  See: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-types.html#ec2-nitro-instances<br/><br/>BEST PRACTICES:<br/>- When enabled: use warm\_prefix\_target to keep prefixes ready (defaults to 1).<br/>- Monitor IP utilization before enabling to ensure your node groups use Nitro instances. | `bool` | `false` |
| <a name="input_enable_s3_csi_driver"></a> [enable\_s3\_csi\_driver](#input\_enable\_s3\_csi\_driver) | Whether to enable mountpoint S3 CSI Driver installation.<br/>S3 buckets have to be created outside of this building block.<br/>More information can be found in [examples](/examples/s3-csi-driver). | `bool` | `false` |
| <a name="input_enable_secrets_store_aws_provider"></a> [enable\_secrets\_store\_aws\_provider](#input\_enable\_secrets\_store\_aws\_provider) | Whether to enable Secrets Store CSI Driver and the AWS provider. You also need to configure [namespace\_for\_secrets\_manager](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_namespace_for_secrets_manager), [secrets\_manager\_arn](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_secrets_manager_arn), [kms\_key\_arn\_for\_secrets\_manager](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_kms_key_arn_for_secrets_manager) for this work | `bool` | `false` |
| <a name="input_hosted_zone"></a> [hosted\_zone](#input\_hosted\_zone) | Route 53 hosted zone in which external-dns will create DNS A records for<br/>Ingress and LoadBalancer resources automatically.<br/>https://github.com/kubernetes-sigs/external-dns<br/><br/>Must be one of the cvs-managed zones:<br/>  com.example.com  ent.example.com  man.example.com<br/>  pdt.example.com  rnd.example.com<br/><br/>Leave empty ("") to disable external-dns. | `string` | `""` |
| <a name="input_instance_types"></a> [instance\_types](#input\_instance\_types) | List of instance types associated with the EKS On-Demand Node Group | `list(string)` | <pre>[<br/>  "m5.large",<br/>  "m5.xlarge"<br/>]</pre> |
| <a name="input_k8s_version_override"></a> [k8s\_version\_override](#input\_k8s\_version\_override) | (Optional — use discouraged.) Overrides the Kubernetes version used when<br/>selecting node AMIs and internal components, independently of the control<br/>plane version discovered from the EKSCluster workspace.<br/><br/>Use only during a rolling cluster upgrade when the control plane has already<br/>been upgraded but nodes are still on the previous version. The value must be<br/>at most one minor version behind the control plane (N-1 skew policy).<br/>See: https://kubernetes.io/releases/version-skew-policy/<br/><br/>Leave null (the default) in all other cases — the module derives the correct<br/>version from the control plane automatically. | `string` | `null` |
| <a name="input_kms_key_arn_for_secrets_manager"></a> [kms\_key\_arn\_for\_secrets\_manager](#input\_kms\_key\_arn\_for\_secrets\_manager) | The ARN of the KMS Key used in conjunction with Secrets Manager | `string` | `null` |
| <a name="input_namespace_for_secrets_manager"></a> [namespace\_for\_secrets\_manager](#input\_namespace\_for\_secrets\_manager) | The k8s namespace (one of [namespaces](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_namespaces) used for the business application) in which the AWS provide for Secrets Store CSI Driver will be used | `string` | `"kube-system"` |
| <a name="input_namespaces"></a> [namespaces](#input\_namespaces) | Kubernetes namespaces to create for application workloads.<br/><br/>The `default` namespace must NOT be used — this is mandated by the CIS<br/>Kubernetes Benchmark and the cvs EKS Hardening Standard. System<br/>namespaces (kube-system, kube-public) are read-only for application teams.<br/><br/>Each namespace receives full RBAC access for the application team and is<br/>wired for Splunk log forwarding automatically.<br/>https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/ | `list(string)` | n/a |
| <a name="input_node_groups_config"></a> [node\_groups\_config](#input\_node\_groups\_config) | Node Groups(s) configuration. Min, Max and Desired size for the ASG, plus instance types, disk size, Node Group type (SPOT/ON\_DEMAND) and if all nodes need to run in a single AZ. Please consider the security implications of using the *additional\_node\_security\_group\_ids* parameter, as the managed security group of the managed nodes should be sufficient | <pre>map(object({<br/>    ami_id                             = optional(string)<br/>    ami_type                           = optional(string)<br/>    k8s_version_override               = optional(string)<br/>    capacity_type                      = string<br/>    desired_size                       = number<br/>    disk_size                          = number<br/>    instance_types                     = list(string)<br/>    labels                             = optional(map(string))<br/>    taints                             = optional(any, {})<br/>    maximum_size                       = number<br/>    minimum_size                       = number<br/>    single_az_node_group               = optional(bool, false)<br/>    additional_node_security_group_ids = optional(list(string), [])<br/>    node_group_name_override           = optional(string)<br/>    availability_zone                  = optional(string)<br/>  }))</pre> | `{}` |
| <a name="input_resource_adoption"></a> [resource\_adoption](#input\_resource\_adoption) | (Internal Use Only) Controls whether Terraform adopts pre-existing<br/>Kubernetes resources (namespaces, service accounts, RBAC) rather than<br/>failing when they already exist.<br/><br/>Set to `false` only when migrating a cluster that was originally built with<br/>EKSClusterResources v2.0.0 or earlier. Once migrated, leave as `false` —<br/>do not flip back to `true` unless rebuilding the cluster from scratch.<br/><br/>See also: https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-vpc-cni-resource-adoption-error.md | `bool` | `true` |
| <a name="input_secrets_manager_arn"></a> [secrets\_manager\_arn](#input\_secrets\_manager\_arn) | The ARN of the Secrets Manager used in this project | `string` | `null` |
| <a name="input_shared_tags"></a> [shared\_tags](#input\_shared\_tags) | A map of the AWS resource tags to apply to all AWS resources within this<br/>environment.<br/>For the list of mandatory tags,<br/>please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)<br/><br/>Example:<br/><br/>shared\_tags = {<br/>  "apms-id"            = "APMS-12345"           // LeanIX APMS ID<br/>  "application-name"   = "My Application Name"  // LeanIX Application Name<br/>  "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address<br/>  "asec-tier"          = "at"                   // One of wt\|at\|dt\|st\|wa\|ss<br/>  "environment-id"     = "test"                 // One of dev\|test\|prod\|deploy<br/>  "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation<br/>  "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address<br/>  "ops-exclude-patch"  = "S1"<br/>  "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag<br/>  "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID<br/>  "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard<br/><br/>References:<br/>  - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx<br/>  - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1<br/>} | `map(string)` | n/a |
| <a name="input_size"></a> [size](#input\_size) | T-shirt size for the default node group. Ignored when `size_override = true`.<br/><br/>\| Size   \| Desired \| Min \| Max \|<br/>\|--------\|---------\|-----\|-----\|<br/>\| xsmall \| 1       \| 1   \| 2   \|<br/>\| small  \| 2       \| 1   \| 4   \|<br/>\| medium \| 4       \| 2   \| 8   \|<br/>\| large  \| 6       \| 3   \| 12  \|<br/>\| xlarge \| 10      \| 5   \| 20  \|<br/><br/>For custom node group configurations use `size_override = true` and<br/>define `node_groups_config` explicitly. | `string` | `"small"` |
| <a name="input_size_override"></a> [size\_override](#input\_size\_override) | Whether to ignore the `size` variable and define custom values for ASG min/desired/max and number of Node Groups | `bool` | `false` |
| <a name="input_splunk_hec_destination"></a> [splunk\_hec\_destination](#input\_splunk\_hec\_destination) | The Splunk destination HTTP collector URL | `string` | `"lusnamsplunkp002.cvs.com"` |
| <a name="input_splunk_hec_token_k8s_events"></a> [splunk\_hec\_token\_k8s\_events](#input\_splunk\_hec\_token\_k8s\_events) | The Splunk destination HTTP collector token for kubernetes events. This variable will be configured via the Splunk variable set in the workspace | `string` | n/a |
| <a name="input_splunk_hec_token_k8s_metrics"></a> [splunk\_hec\_token\_k8s\_metrics](#input\_splunk\_hec\_token\_k8s\_metrics) | The Splunk destination HTTP collector token for kubernetes metrics. This variable will be configured via the Splunk variable set in the workspace | `string` | n/a |
| <a name="input_splunk_hec_token_k8s_objects"></a> [splunk\_hec\_token\_k8s\_objects](#input\_splunk\_hec\_token\_k8s\_objects) | The Splunk destination HTTP collector token for kubernetes objects. This variable will be configured via the Splunk variable set in the workspace | `string` | n/a |
| <a name="input_splunk_otel_resources"></a> [splunk\_otel\_resources](#input\_splunk\_otel\_resources) | Resource limits for the Splunk OTel agent | <pre>object({<br/>    limits = object({<br/>      cpu    = string<br/>      memory = string<br/>    })<br/>  })</pre> | <pre>{<br/>  "limits": {<br/>    "cpu": "200m",<br/>    "memory": "500Mi"<br/>  }<br/>}</pre> |
| <a name="input_terraform_workspace"></a> [terraform\_workspace](#input\_terraform\_workspace) | **(Internal Use Only)** Do not set unless strictly required.<br/>The name of the Terraform Enterprise Workspace for use in the contexts where<br/>`terraform.workspace` is unset or needs to be overridden<br/>(e.g. terratest, sandboxes, terraform validate, etc) | `string` | `""` |
| <a name="input_tf_cluster_id"></a> [tf\_cluster\_id](#input\_tf\_cluster\_id) | Key used to select a cluster from the control plane workspace outputs map.<br/>Defaults to "cluster1" which covers the standard single-cluster-per-workspace<br/>pattern. Only set this if you are using the multiple\_clusters\_per\_workspace<br/>example and need to target a specific cluster. | `string` | `"cluster1"` |
| <a name="input_tf_cluster_organization"></a> [tf\_cluster\_organization](#input\_tf\_cluster\_organization) | The Terraform Cloud organisation containing the control plane workspace. Almost always "cvs". | `string` | n/a |
| <a name="input_tf_cluster_workspace"></a> [tf\_cluster\_workspace](#input\_tf\_cluster\_workspace) | Name of the Terraform Cloud workspace that deployed the EKS control plane<br/>(terraform-aws-EKSCluster). This module reads the control plane outputs<br/>(cluster name, OIDC provider ARN, security group IDs, region) from that<br/>workspace via the tfe\_outputs data source.<br/><br/>Must match the workspace name exactly as it appears in Terraform Cloud.<br/>Example: "myapp-dev-Resources" | `string` | n/a |
| <a name="input_vault_aws_access_credentials"></a> [vault\_aws\_access\_credentials](#input\_vault\_aws\_access\_credentials) | Vault AWS access credentials for use by Ansible in AAP for AWS CLI operations | <pre>object({<br/>    access_key     = string<br/>    secret_key     = string<br/>    security_token = string<br/>  })</pre> | n/a |
| <a name="input_warm_prefix_target"></a> [warm\_prefix\_target](#input\_warm\_prefix\_target) | Number of /28 IP prefixes to keep ready in advance when prefix delegation is enabled.<br/><br/>Only applicable when enable\_prefix\_delegation = true.<br/>If not specified, defaults to 1 when prefix delegation is enabled.<br/>If specified, overrides the default.<br/><br/>Increasing this value improves cold-start pod provisioning but uses more IPs.<br/>Typical values: 1-3. Higher values provide faster pod launches but consume more IPs. | `number` | `null` |
| <a name="input_wiz_broker_client_id"></a> [wiz\_broker\_client\_id](#input\_wiz\_broker\_client\_id) | Client ID of the Wiz service account (Kubernetes Connector). This variable will be configured via the Wiz variable set in the workspace | `string` | n/a |
| <a name="input_wiz_broker_secret"></a> [wiz\_broker\_secret](#input\_wiz\_broker\_secret) | Client token of the Wiz service account(Kubernetes Connector). This variable will be configured via the Wiz variable set in the workspace | `string` | n/a |
| <a name="input_wiz_client_id"></a> [wiz\_client\_id](#input\_wiz\_client\_id) | Client ID of the Wiz service account(GraphQL API). This variable will be configured via the Wiz variable set in the workspace | `string` | n/a |
| <a name="input_wiz_secret"></a> [wiz\_secret](#input\_wiz\_secret) | Client token of the Wiz service account (GraphQL API). This variable will be configured via the Wiz variable set in the workspace | `string` | n/a |

## Outputs

No outputs.

<!-- END_TF_DOCS -->