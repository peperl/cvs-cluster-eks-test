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
