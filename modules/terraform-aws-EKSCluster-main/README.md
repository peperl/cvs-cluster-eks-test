<!-- BEGIN_TF_DOCS -->

# AWS EKS Cluster Control Plane Building Block

> 🟢 **New to cvs EKS?** Start with the **[Getting Started tutorial](docs/tutorials/getting-started.md)** — it walks you through both workspaces end-to-end. If your TFC workspaces aren’t provisioned yet, begin at the [New TFC Project / IaC Pipeline guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline).

## Overview

The **EKSCluster Building Block** is a cvs standardized Terraform module that provisions and manages the **AWS EKS control plane** (Kubernetes API server, etcd, and cluster networking). This module is part of the two-workspace EKS deployment pattern and works in conjunction with the [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) module to create complete, production-ready Kubernetes clusters.

### What This Building Block Does

✅ **Creates a fully managed EKS control plane** with:
- Kubernetes API server and etcd across 3 Availability Zones
- KMS encryption for Kubernetes secrets using cvs's `TEC-EKS` key
- Private API endpoint (accessible only from cvs networks)
- CloudWatch logging for audit and control plane diagnostics
- OIDC provider for IAM Roles for Service Accounts (IRSA)

✅ **Provides secure networking** with:
- Integration with cvs Shared VPC in private subnets
- Security groups for cluster and node communication
- Network policies and firewall rules per cvs security standards
- Support for custom webhook and service communication ports

✅ **Enforces cvs standards** via:
- Automatic cluster naming per cvs conventions (REGION+APMS_ID format)
- Mandatory tag validation and normalization via SharedTags module
- Compliance with cvs EKS Standard (TPMS-00984)
- Audit logging and observability integration

### What You Get

When you deploy this module, you receive:

| Item | Details |
|------|---------|
| **EKS Cluster** | Production-ready Kubernetes control plane (v1.25+) |
| **Cluster Endpoint** | Kubernetes API endpoint (used by kubectl, controllers, nodes) |
| **OIDC Provider** | For IAM-based Kubernetes service account authentication |
| **Node Security Group** | Preconfigured with least-privilege rules for worker nodes |
| **CloudWatch Logs** | Audit, API, authenticator, scheduler logs automatically enabled |
| **Managed Add-ons** | kube-proxy (EKS-managed), Pod Identity Agent |
| **KMS Key** | All Kubernetes secrets encrypted using `TEC-EKS` key |

### What's NOT Included

The following are managed separately by [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources):
- Worker nodes and node groups
- Kubernetes controllers (ALB, autoscaler, external-dns, etc.)
- CSI drivers (EBS, EFS, Secrets Manager)
- Monitoring and logging agents (Splunk, Wiz, AppDynamics)
- Application namespaces and RBAC configuration

### Two-Workspace Deployment Pattern

This module deploys **control plane only**. Complete clusters require two workspaces:

```
Workspace 1: terraform-aws-EKSCluster (this module)
  ↓ Outputs cluster details
Workspace 2: terraform-aws-EKSClusterResources
  ↓ Reads cluster outputs, deploys nodes + controllers
Complete Kubernetes Cluster (control + data planes)
```

See [Two-Workspace Architecture](docs/explanation/two-workspace-architecture.md) for details.

---

## Documentation

**This module's documentation**:
- **[docs/](docs/README.md)** - Tutorials, how-to guides, explanation, and ADRs
- **[Two-Workspace Architecture](docs/explanation/two-workspace-architecture.md)** - Why control and data planes are separate

**EKSClusterResources documentation**: See [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)

---

## Important Notes

**Version Requirements**:
- Module version 2.0.0+: Proceed directly to the instructions below
- Upgrading from version < 2.0.0: Set `enable_cluster_creator_admin_permissions = false`
- Module version 5.0.0+: Requires AWS provider >= 6.23 (configure in `terraform.tf`: `version = "~> 6.23"`)

**Deployment Pattern**:
This module ([terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster)) creates the **EKS control plane only**. Worker nodes and cluster resources are deployed separately using the [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) module in a second Terraform Cloud workspace. See [Two-Workspace Architecture](docs/explanation/two-workspace-architecture.md) for details.

**Module Relationship**:
```
terraform-aws-EKSCluster (this module)
    ↓ outputs cluster details
terraform-aws-EKSClusterResources (data plane module)
    ↓ reads via tfe_outputs data source
Worker Nodes + Controllers + Monitoring
```

---

## Deployment Instructions

### Step 1: Provision Terraform Cloud Workspaces

Use the Harness IDP self-service workflow to provision your Terraform Cloud project and workspaces:

**Documentation**: [New TFC Project IaC Pipeline](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)

**Provisioning URL**: [Harness TFC Workspace Provisioner](https://app.harness.io/ng/account/etUzqvIyRSixpOWJqF4_Qg/module/idp/create/templates/account/Terraform_Cloud_Workspace_Provisioner_v3)

The Harness workflow will automatically:
- Create your APMS-ID scoped Terraform Cloud project
- Provision initial workspaces for dev/tst/prd environments
- Configure workspace settings (working directory, VCS connection, run triggers)
- Attach required variable sets (splunk-tokens, wiz-credentials, hcp-vault-prd-metadata, SecTools-integrations)
- Create Okta-linked teams for access control

**Note**: You'll need **two sets of workspaces**:
1. **Control Plane Workspaces**: `<project>-Resources` (for [terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster))
2. **Cluster Resources Workspaces**: `<project>-EKS-Resources` (for [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources))

Request both workspace sets via the Harness workflow.

### Step 2: Request Access to Workspaces

Use [MyAccess](https://myaccess.cvs.com) to request membership in the Terraform developer group:

**Group naming pattern**: `okta-terraform-<APMS-ID>-<org>-developer`

**Example**: `okta-terraform-90123-ent-developer` (where `ent` is your organization name and `90123` is your APMS-ID)

### Step 3: Structure Your IaC Repository

Create the following directory structure in your GitHub repository:

```
your-application-iac/
├── iac/
│   ├── dev/
│   │   ├── resources/                    # Control Plane Workspace (Step 1)
│   │   │   ├── eks-cluster.tf            # terraform-aws-EKSCluster module
│   │   │   ├── main.tf                   # Other AWS resources (optional)
│   │   │   ├── outputs.tf                # Required cluster outputs
│   │   │   ├── providers.tf
│   │   │   ├── terraform.tf
│   │   │   └── variables.tf
│   │   │
│   │   └── eks-cluster-resources/        # Data Plane Workspace (Step 2)
│   │       ├── eks-cluster-resources.tf  # terraform-aws-EKSClusterResources module
│   │       ├── outputs.tf
│   │       ├── providers.tf
│   │       ├── terraform.tf
│   │       └── variables.tf
│   │
│   ├── tst/
│   │   ├── resources/                    # terraform-aws-EKSCluster
│   │   └── eks-cluster-resources/        # terraform-aws-EKSClusterResources
│   │
│   └── prd/
│       ├── resources/                    # terraform-aws-EKSCluster
│       └── eks-cluster-resources/        # terraform-aws-EKSClusterResources
```

**Reference**: See complete example at [`examples/basic/`](./examples/basic/) in this repository.

### Step 4: Verify Workspace Configuration

The Harness workflow should have automatically configured your workspaces. Verify in [Terraform Cloud](https://app.terraform.io):

**For Control Plane Workspaces** (`<project>-Resources`):
- **Terraform Working Directory**: `iac/dev/resources` (dev), `iac/tst/resources` (tst), `iac/prd/resources` (prd)
- **Version Control**: Connected to your GitHub repository
- **Run Triggers**: "Only trigger runs when files in specified paths change" (Prefix syntax)
- **Trigger Paths**: `iac/dev/resources/**/*` (for dev workspace)
- **Region Variable** (optional): Add workspace variable `region` if cluster region differs from `us-east-1`

If not configured automatically, set these manually in **Settings → General** and **Settings → Version Control**.

### Step 5: Create Control Plane Configuration

**Option A (Recommended)**: Copy the complete example from [`examples/basic/`](./examples/basic/) in this repository to your `iac/dev/resources/` directory.

**Option B**: Start from [Blank-Template](https://github.com/cvs/Blank-Template) and add the EKS module.

Create `iac/dev/resources/main.tf`:

```hcl
module "eks_cluster" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.0"

  # Required: cvs standard tags (from shared-tags.tf)
  shared_tags = local.shared_tags

  # VPC from cvs Shared VPC (set in parameters.auto.tfvars)
  vpc_id = var.vpc_id

  # Kubernetes version (set in parameters.auto.tfvars)
  k8s_version = var.k8s_version

  # Optional: Additional security group rules for node communication
  # node_security_group_additional_rules = {
  #   # Example: Allow specific webhook ports
  #   ingress_webhook_9443 = {
  #     description                   = "Cluster API to node 9443/tcp webhook"
  #     protocol                      = "tcp"
  #     from_port                     = 9443
  #     to_port                       = 9443
  #     type                          = "ingress"
  #     source_cluster_security_group = true
  #   }
  # }
}

# Required outputs for EKSClusterResources module
output "cluster_name" {
  description = "EKS cluster name (auto-generated from shared_tags)"
  value       = module.eks_cluster.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.eks_cluster.cluster_endpoint
}

output "cluster_ca_cert" {
  description = "EKS cluster certificate authority data (base64 encoded)"
  value       = module.eks_cluster.cluster_certificate_authority_data
  sensitive   = true
}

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
```

**Important**: Also copy the supporting files from [`examples/basic/`](./examples/basic/):
- `shared-tags.tf` - Tag validation and normalization
- `variables.tf` - Input variable definitions
- `parameters.auto.tfvars` - Variable values (update with your actual values)
- `terraform.tf` - Backend and provider requirements
- `providers.tf` - AWS and Vault provider configuration
- `locals.tf` - Local variable definitions

### Step 6: Deploy the Control Plane

Commit your code to GitHub and push to trigger the Terraform Cloud run:

```bash
git add iac/dev/resources/
git commit -m "Add EKS control plane configuration"
git push
```

Terraform Cloud will automatically:
1. Trigger a plan
2. Display the plan for review
3. Wait for approval (if workspace requires approval)
4. Apply the configuration (~15 minutes for cluster creation)

**Monitor the run** in the Terraform Cloud UI.

### Step 7: Provision Cluster Resources Workspaces

Use the Harness IDP workflow again to create the **EKS-Resources** workspaces:

**Documentation**: [New TFC Project IaC Pipeline](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)

**Provisioning URL**: [Harness TFC Workspace Provisioner](https://app.harness.io/ng/account/etUzqvIyRSixpOWJqF4_Qg/module/idp/create/templates/account/Terraform_Cloud_Workspace_Provisioner_v3)

The workflow will configure:
- **Terraform Working Directory**: `iac/dev/eks-cluster-resources`
- **Version Control**: Same GitHub repository
- **Run Triggers**: `iac/dev/eks-cluster-resources/**/*`
- **Variable Sets**: splunk-tokens, wiz-credentials, hcp-vault-prd-metadata, SecTools-integrations

### Step 8: Configure Cluster Resources

Create `iac/dev/eks-cluster-resources/eks-cluster-resources.tf`:

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 5.0"

  # Link to control plane workspace (created in Step 6)
  tf_cluster_workspace    = "tec-ent-myapp-dev-12345-Resources"
  tf_cluster_organization = "cvs"

  # Simple t-shirt sizing (or use size_override for custom node groups)
  size = "medium"

  # Application namespaces
  namespaces = ["frontend", "backend", "monitoring"]

  # DNS zone for external-dns
  hosted_zone = "ent.example.com"

  # Monitoring tokens (from TFE variable sets)
  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret
}
```

**Important Variables**:
- `tf_cluster_workspace`: Name of the workspace that deployed the control plane (from Step 6)
- `tf_cluster_organization`: Your Terraform Cloud organization name

See [terraform-aws-EKSClusterResources documentation](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main/docs) for complete configuration options and examples.

### Step 9: Deploy Cluster Resources

Commit and push to trigger the resources deployment:

```bash
git add iac/dev/eks-cluster-resources/
git commit -m "Add EKS cluster resources configuration"
git push
```

Terraform Cloud will:
1. Read control plane outputs via `tfe_outputs` data source
2. Create node groups (~10 minutes)
3. Deploy controllers and monitoring agents (~5 minutes)

**Total deployment time**: ~15-20 minutes

---

## Security Group Configuration

This module creates node security groups with the following default rules:

**Ingress**:
- Node-to-node communication on ephemeral ports (1025-65535)
- Cluster control plane to nodes on kubelet port (10250)
- Cluster control plane to nodes on webhook ports (443, 8443, 9443)

**Egress**:
- All outbound traffic allowed

### Adding Custom Security Group Rules

For additional webhook ports or custom communication patterns, use the `node_security_group_additional_rules` variable:

```hcl
node_security_group_additional_rules = {
  ingress_cluster_4000_webhook = {
    description                   = "Cluster API to node 4000/tcp webhook"
    protocol                      = "tcp"
    from_port                     = 4000
    to_port                       = 4000
    type                          = "ingress"
    source_cluster_security_group = true
  }

  ingress_cluster_5000_webhook = {
    description                   = "Cluster API to node 5000/tcp webhook"
    protocol                      = "tcp"
    from_port                     = 5000
    to_port                       = 5000
    type                          = "ingress"
    source_cluster_security_group = true
  }

  # Allow communication from specific security group
  ingress_from_database = {
    description              = "Allow node to database communication"
    protocol                 = "tcp"
    from_port                = 5432
    to_port                  = 5432
    type                     = "ingress"
    source_security_group_id = "sg-0123456789abcdef0"
  }
}
```

---

## What This Module Creates

**EKS Control Plane**:
- Managed Kubernetes API server and etcd across 3 Availability Zones
- Private API endpoint (accessible only from cvs networks)
- KMS encryption for Kubernetes secrets using cvs's `TEC-EKS` key

**IAM Resources**:
- Cluster IAM role with required AWS permissions
- OIDC provider for IAM Roles for Service Accounts (IRSA)

**Security**:
- Cluster security group
- Node security group with least-privilege rules
- Security group rules for control plane and node communication

**Networking**:
- ENIs in private subnets for control plane
- Integration with cvs Shared VPC

**Logging**:
- CloudWatch log groups for cluster audit logs
- API server, authenticator, controller manager, and scheduler logs

**Cluster Add-ons**:
- `eks-pod-identity-agent` (for EKS Pod Identity)
- `kube-proxy` (for Kubernetes networking)

---

## What This Module Does NOT Create

The following resources are managed by the [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) module:

- Worker nodes (managed node groups)
- Kubernetes controllers (ALB controller, cluster autoscaler, external-dns)
- CSI drivers (EBS, EFS, S3, Secrets Manager)
- Monitoring agents (Splunk, Wiz, AppDynamics)
- Application namespaces and RBAC configurations
- VPC CNI configuration

---

## Cluster Naming Convention

Per [cvs Naming Standards](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions), EKS cluster names follow this format:

**Pattern**: `<REGION_CODE><APMS_ID>-EKS-<ENV><SEQ>`

**Example**: `USVGA12345-EKS-P001`

Where:
- `USVGA`: US Virginia region code
- `12345`: APMS ID from shared_tags
- `EKS`: Resource type identifier
- `P`: Environment (D=Dev, T=Test, P=Prod)
- `001`: Sequence number (for multiple clusters)

The module automatically generates the cluster name based on your shared_tags.

---

## Next Steps

After deploying both the control plane and cluster resources, refer to the [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) repository for guides on kubectl access, application deployment, CI/CD, and ingress.

---

## Support

**For EKS Cluster Issues**:
- Mode 1 Teams: [Cloud Requests Portal](http://cvs.info/CloudRequests)
- Mode 2 Teams: Email AIDE Architecture team

**For Terraform Cloud Workspace Issues**:
- [New TFC Project IaC Pipeline Documentation](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)

**For General Questions**:
- [cvs EKS User Guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide)
- [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)

---

## Related Modules and Documentation

**EKS Building Blocks**:
- **[terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster)** (this module) - EKS control plane
  - [Module Variables](https://github.com/cvs/terraform-aws-EKSCluster#inputs)
  - [Module Outputs](https://github.com/cvs/terraform-aws-EKSCluster#outputs)
  - [Example Configuration](./examples/basic/)

- **[terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)** - EKS data plane (worker nodes, controllers, monitoring)

**Supporting Modules**:
- **[terraform-aws-SharedTags](https://github.com/cvs/terraform-aws-SharedTags)** - Tag validation and normalization
- **[Blank-Template](https://github.com/cvs/Blank-Template)** - IaC repository structure template

**Standards and Policies**:
- [AWS Tagging Standard v3.3](https://cvs.atlassian.net/wiki/spaces/CCE/pages/6223003740/AWS+Tagging+Standard+Version+3.3)
- [AWS Services Naming Conventions](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions)

# Basic Usage Example

This example demonstrates deploying an EKS cluster control plane with the minimum required configuration.

## Complete Example Files

```hcl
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

// ============================================================================
// EKS CLUSTER VARIABLES
// ============================================================================
//
// This file defines the input variables required for deploying an EKS cluster
// control plane using the terraform-aws-EKSCluster Building Block.
//
// Most values should be set in parameters.auto.tfvars for your environment.
//
// ============================================================================

// ----------------------------------------------------------------------------
// VPC Configuration (REQUIRED)
// ----------------------------------------------------------------------------

variable "vpc_id" {
  type        = string
  description = <<-EOT
  VPC ID from cvs Shared VPC where the EKS cluster will be deployed.

  The cluster will use:
  - App subnets for worker nodes (deployed by EKSClusterResources module)
  - EKS subnets (100.64.64.0/18) for pod networking
  - Private API endpoint (no public access)

  Contact Cloud Platform team for your VPC ID if you don't have it.

  Example: vpc-0123456789abcdef0
  EOT

  validation {
    condition     = can(regex("^vpc-[a-z0-9]{8,}$", var.vpc_id))
    error_message = "VPC ID must be a valid AWS VPC identifier (format: vpc-xxxxxxxxx)."
  }
}

// ----------------------------------------------------------------------------
// Kubernetes Version (REQUIRED)
// ----------------------------------------------------------------------------

variable "k8s_version" {
  type        = string
  description = <<-EOT
  Kubernetes version for the EKS cluster control plane.

  Must match available cvs Golden AMI versions. Coordinate with AIDE
  Engineering for available versions.

  Supported versions (as of 2026):
  - 1.31
  - 1.32
  - 1.33
  - 1.34
  - 1.35 (recommended for new clusters)

  The EKSClusterResources module will automatically use matching AMI version
  for worker nodes.

  Example: "1.35"
  EOT

  default = "1.35"

  validation {
    condition     = can(regex("^1\\.(3[0-9])$", var.k8s_version))
    error_message = "Kubernetes version must be 1.30 or higher (format: 1.XX)."
  }
}

// ----------------------------------------------------------------------------
// AWS Region (REQUIRED)
// ----------------------------------------------------------------------------

variable "primary_region" {
  type        = string
  description = <<-EOT
  The primary AWS region where the EKS cluster will be deployed.

  Valid regions are limited to cvs Enterprise Cloud (TEC) approved regions.
  The region determines the cluster name prefix according to cvs naming
  standards (e.g., USVGA for us-east-1, USORE for us-west-2).

  Supported regions:
  - us-east-1      (USVGA - US East N. Virginia) - DEFAULT
  - us-west-2      (USORE - US West Oregon)
  - ap-northeast-1 (JPTYO - Asia Pacific Tokyo)
  - ap-southeast-1 (SGSIN - Asia Pacific Singapore)
  - eu-central-1   (DEFRA - Europe Frankfurt)
  - eu-west-1      (IEDUB - Europe Dublin)
  EOT

  default = "us-east-1"

  validation {
    condition = contains([
      "us-east-1",      // USVGA - US East (N. Virginia)
      "us-west-2",      // USORE - US West (Oregon)
      "ap-northeast-1", // JPTYO - Asia Pacific (Tokyo)
      "ap-southeast-1", // SGSIN - Asia Pacific (Singapore)
      "ap-southeast-3", // IDJKT Jakarta
      "eu-central-1",   // DEFRA - Europe (Frankfurt)
      "eu-west-1"       // IEDUB - Europe (Dublin)
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, eu-central-1, or eu-west-1"
  }
}

// ============================================================================
// EKS CLUSTER OUTPUTS
// ============================================================================
//
// These outputs are defined in main.tf alongside the eks_cluster module.
// They are REQUIRED for the EKSClusterResources module to consume via the
// tfe_outputs data source.
//
// DO NOT REMOVE OR RENAME the outputs in main.tf:
//   - cluster_name
//   - cluster_endpoint
//   - cluster_ca_cert
//   - oidc_provider_arn
//   - node_security_group_id
//   - vpc_id
//   - shared_tags
//
// See main.tf lines 157-191 for output definitions.
//
// ============================================================================

// ============================================================================
// TERRAFORM CONFIGURATION
// ============================================================================
//
// This file configures Terraform providers and backend for the EKS cluster
// control plane workspace.
//
// ⚠️  REQUIRED: Update the workspace name below before running terraform init
//
// ============================================================================

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      // NOTE: EKSCluster module v5.0+ requires AWS provider v6.23+
      // This version contains breaking changes from v5.x
      //
      // For upgrade documentation, see:
      // https://cvs.atlassian.net/wiki/x/joFvgAE
      version = "~> 6.23"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ────────────────────────────────────────────────────────────────────
      // ⚠️  REQUIRED: Update workspace name before terraform init
      // ────────────────────────────────────────────────────────────────────
      //
      // This is the CONTROL PLANE workspace created via Harness IDP workflow.
      //
      // To find your workspace name:
      //   1. Go to https://app.terraform.io/app/cvs/workspaces
      //   2. Find your control plane workspace (e.g., *-Resources)
      //   3. Copy the exact workspace name
      //
      // Workspace naming pattern:
      //   tec-<org_n1>-<org_n2>-<env>-<apms_id>-Resources
      //
      // Example:
      //   tec-ent-myapp-dev-12345-Resources
      //
      // Important:
      //   - This is for the CONTROL PLANE workspace (EKSCluster module)
      //   - You'll need a SECOND workspace for cluster resources later
      //     (see EKSClusterResources module documentation)
      //
      // For detailed instructions:
      // https://github.com/cvs/terraform-aws-EKSCluster/blob/main/Intro.md#step-4-verify-workspace-configuration
      //
      // ────────────────────────────────────────────────────────────────────

      name = "tec-ent-abc-dev-12345-Resources" // ⚠️ UPDATE THIS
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

// ============================================================================
// EKS-SPECIFIC CONFIGURATION
// ============================================================================

# vpc_id = "vpc-0123456789abcdef0" // ⚠️ REPLACE with your cvs Shared VPC ID
vpc_id = "vpc-0539fec565bdaa8c3" // tec-dce-inn-dev, us-east-1 (vpc-0539fec565bdaa8c3 / tec-net-nam-dev-ent-shr-vpc-us-east-1)


k8s_version = "1.31" // Recommended for new clusters (coordinate with AIDE Engineering)

// ============================================================================
// SHARED TAGS CONFIGURATION
// ============================================================================
//
// NOTE: Shared tags are defined in shared-tags.tf using the var.shared_tags
//       variable. Update shared-tags.tf to modify your tags.
//
//       This file (parameters.auto.tfvars) is for setting the tag VALUES.
//       The module call in main.tf uses: shared_tags = local.shared_tags
//
// See shared-tags.tf for tag definitions and validation.
// ============================================================================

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

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.23 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.46.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_eks"></a> [eks](#module\_eks) | terraform-aws-modules/eks/aws | ~> 21.10 |
| <a name="module_validator"></a> [validator](#module\_validator) | app.terraform.io/cvs/SharedTags/aws | ~> 2.1 |

## Resources

| Name | Type |
|------|------|
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_ec2_managed_prefix_list.cvs-internal-pl](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ec2_managed_prefix_list) | data source |
| [aws_eks_clusters.existing_clusters](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/eks_clusters) | data source |
| [aws_kms_alias.eks](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/kms_alias) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_subnets.eks_primary_subnets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets) | data source |

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| <a name="input_enable_cluster_creator_admin_permissions"></a> [enable\_cluster\_creator\_admin\_permissions](#input\_enable\_cluster\_creator\_admin\_permissions) | If you built your cluster using a version < 2.0.0 of this module, then set this to `false`.<br/>The transition from `CONFIG_MAP` to `API_AND_CONFIG_MAP` will add the cluster creator access entry for you.<br/>Alternatively, if you built your cluster with a version > 2.0.0 of this module, then this should be set to `true`, which is also the default behavior. | `bool` | `true` |
| <a name="input_k8s_version"></a> [k8s\_version](#input\_k8s\_version) | Kubernetes `<major>.<minor>` version to use for the EKS cluster (i.e.: `1.35`) | `string` | `"1.35"` |
| <a name="input_node_security_group_additional_rules"></a> [node\_security\_group\_additional\_rules](#input\_node\_security\_group\_additional\_rules) | Additional ingress/egress rules to attach to the node security group.<br/>Set `source_cluster_security_group = true` to use the cluster security group as the source<br/>(required for admission webhooks — e.g., cert-manager on 9443, Istio on 15017).<br/><br/>Each rule key is arbitrary; rule attributes follow the aws\_security\_group\_rule schema:<br/>https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule<br/><br/>Example — open webhook port for cert-manager:<br/>  ingress\_webhook\_9443 = {<br/>    description                   = "Cluster API to node 9443/tcp"<br/>    protocol                      = "tcp"<br/>    from\_port                     = 9443<br/>    to\_port                       = 9443<br/>    type                          = "ingress"<br/>    source\_cluster\_security\_group = true<br/>  } | `any` | `{}` |
| <a name="input_shared_tags"></a> [shared\_tags](#input\_shared\_tags) | A map of the AWS resource tags to apply to all AWS resources within this<br/>environment.<br/>For the list of mandatory tags,<br/>please refer to the [Tagging Standard](https://example.com/sites/AIDE/SitePages/Tagging-Standard.aspx)<br/><br/>Example:<br/><br/>shared\_tags = {<br/>  "apms-id"            = "APMS-12345"           // LeanIX APMS ID<br/>  "application-name"   = "My Application Name"  // LeanIX Application Name<br/>  "application-owner"  = "john.doe@cvs.com"  // Must be valid cvs Email Address<br/>  "asec-tier"          = "at"                   // One of wt\|at\|dt\|st\|wa\|ss<br/>  "environment-id"     = "test"                 // One of dev\|test\|prod\|deploy<br/>  "is-multi-tenant"    = "False"                // True or False. A4C or Migration Factory Team Designation<br/>  "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid cvs Email Address<br/>  "ops-exclude-patch"  = "S1"<br/>  "recovery-tier"      = "Tier 3"               // Tier 1-4. LeanIX Recovery Tier Tag<br/>  "service-ci-id"      = "BSN1234567"           // Business Application Service CI ID<br/>  "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard<br/><br/>References:<br/>  - https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx<br/>  - https://cvs.atlassian.net/wiki/spaces/CCE/pages/4094263334/AWS+Tagging+Standard+Version+3.1<br/>} | `map(string)` | n/a |
| <a name="input_suffix_override"></a> [suffix\_override](#input\_suffix\_override) | To be used in AWS accounts where there is an existing EKS cluster for the same apms-id and region | `number` | `0` |
| <a name="input_terraform_workspace"></a> [terraform\_workspace](#input\_terraform\_workspace) | **(Internal Use Only)** Do not set unless strictly required.<br/>The name of the Terraform Enterprise Workspace for use in the contexts where<br/>`terraform.workspace` is unset or needs to be overridden<br/>(e.g. terratest, sandboxes, terraform validate, etc) | `string` | `""` |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | The shared VPC id in which the EKS cluster will operate | `string` | n/a |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | The name/id of the EKS cluster. Will block on cluster creation until the cluster is really ready |
| <a name="output_node_security_group_id"></a> [node\_security\_group\_id](#output\_node\_security\_group\_id) | ID of the node shared security group |
| <a name="output_oidc_provider_arn"></a> [oidc\_provider\_arn](#output\_oidc\_provider\_arn) | The ARN of the OIDC Provider |
| <a name="output_region"></a> [region](#output\_region) | The AWS region in which the EKS cluster was created |
| <a name="output_shared_tags"></a> [shared\_tags](#output\_shared\_tags) | The Tags which were applied to the EKS Cluster. We'll reuse them for the rest of the cluster resources |
| <a name="output_update-kubeconfig"></a> [update-kubeconfig](#output\_update-kubeconfig) | AWS CLI command to create kubeconfig for the EKS cluster |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | The shared VPC id in which the EKS cluster has been created |

<!-- END_TF_DOCS -->