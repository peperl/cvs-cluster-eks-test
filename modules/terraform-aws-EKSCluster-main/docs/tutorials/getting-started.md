# Getting Started: Deploy Your First EKS Cluster

This tutorial walks you through deploying a complete AWS EKS cluster using cvs Building Blocks. By the end, you'll have a working Kubernetes cluster ready for applications.

**Time**: 30-40 minutes  
**Prerequisites**: Terraform Cloud account, GitHub access, AWS account, MyAccess enrollment  
**Difficulty**: Intermediate

## What You'll Learn

- How to provision Terraform Cloud workspaces using Harness IDP
- How to structure your Infrastructure-as-Code repository
- How to deploy the EKS control plane using this Building Block
- How to deploy worker nodes using terraform-aws-EKSClusterResources
- How to verify your cluster is working

## Prerequisites

Before starting, ensure you have:

1. **Terraform Cloud Access**: Organization name (from your IT onboarding)
2. **GitHub Repository**: For your Infrastructure-as-Code (fork [Blank-Template](https://github.com/cvs/Blank-Template) if new)
3. **AWS Account**: Access to at least one AWS account (dev preferred for learning)
4. **MyAccess Account**: For requesting Okta group membership
5. **Terraform CLI**: Installed locally (version 1.5+)
6. **kubectl**: Installed locally for cluster verification

## Architecture Overview

You'll deploy in two phases using two separate Terraform workspaces:

```
Phase 1: Control Plane (this Building Block)
┌─────────────────────────────────────┐
│ Workspace: myapp-dev-Resources      │
├─────────────────────────────────────┤
│ • EKS Control Plane                 │
│ • API Server & etcd                 │
│ • OIDC Provider (IRSA)              │
│ • CloudWatch Logs                   │
│ • Outputs: cluster_name, endpoint   │
└─────────────────────────────────────┘
              ↓ outputs cluster details
Phase 2: Data Plane (terraform-aws-EKSClusterResources)
┌─────────────────────────────────────┐
│ Workspace: myapp-dev-EKS-Resources  │
├─────────────────────────────────────┤
│ • Worker Node Groups                │
│ • Kubernetes Controllers            │
│ • CSI Drivers (EBS, EFS)            │
│ • Monitoring Agents                 │
│ • Application Namespaces            │
└─────────────────────────────────────┘
            ↓
Complete Kubernetes Cluster (Control + Data Planes)
```

## Step 1: Request Terraform Cloud Workspaces

> If your team is new to cvs IaC, the **[New TFC Project / IaC Pipeline guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)** is the authoritative starting point — it covers workspace provisioning, access requests, and repository setup in full. The steps below summarise the process.

Use Harness IDP to provision your Terraform Cloud infrastructure automatically.

1. **Open the Provisioner**: [Terraform Cloud Workspace Provisioner](https://app.harness.io/ng/account/etUzqvIyRSixpOWJqF4_Qg/module/idp/create/templates/account/Terraform_Cloud_Workspace_Provisioner_v3)

2. **Fill in the Form**:
   - **Application Name**: myapp (use your actual application name)
   - **APMS ID**: Your 5-digit APMS ID from shared_tags
   - **Organization**: Your organization name (ent, phr, etc.)
   - **GitHub Repository**: Your IaC repository (e.g., `myapp-iac`)
   - **Workspace Type**: Select both Control Plane and Data Plane

3. **Submit**: The workflow will create:
   - `myapp-dev-Resources` (control plane)
   - `myapp-dev-tst-Resources` (control plane)
   - `myapp-dev-prd-Resources` (control plane)
   - `myapp-dev-EKS-Resources` (data plane)
   - `myapp-tst-EKS-Resources` (data plane)
   - `myapp-prd-EKS-Resources` (data plane)

4. **Verify in TFC**: Log in to [Terraform Cloud](https://app.terraform.io) and confirm workspaces appear under your organization.

## Step 2: Request Access to Workspaces

1. **Open MyAccess**: [MyAccess Portal](https://myaccess.cvs.com)

2. **Search for Terraform Group**: Search for `okta-terraform-<APMS-ID>-<org>-developer`
   - Example: `okta-terraform-12345-ent-developer`

3. **Request Access**: Submit your request and wait for approval (usually 1-2 hours)

4. **Verify**: Log back into [Terraform Cloud](https://app.terraform.io) - you should now see your workspaces

## Step 3: Structure Your Repository

Clone your IaC repository and create the directory structure:

```bash
cd your-application-iac
mkdir -p iac/{dev,tst,prd}/{resources,eks-cluster-resources}
```

Create the structure:

```
your-application-iac/
└── iac/
    ├── dev/
    │   ├── resources/                    # Control plane for dev
    │   │   ├── eks-cluster.tf           
    │   │   ├── main.tf                  
    │   │   ├── outputs.tf               
    │   │   ├── providers.tf             
    │   │   ├── terraform.tf             
    │   │   ├── variables.tf             
    │   │   ├── parameters.auto.tfvars   
    │   │   ├── shared-tags.tf           
    │   │   └── locals.tf                
    │   └── eks-cluster-resources/        # Data plane for dev
    │       ├── main.tf
    │       ├── outputs.tf
    │       ├── providers.tf
    │       ├── terraform.tf
    │       └── variables.tf
    ├── tst/                              # Testing environment (same structure)
    │   ├── resources/
    │   └── eks-cluster-resources/
    └── prd/                              # Production (same structure)
        ├── resources/
        └── eks-cluster-resources/
```

## Step 4: Copy Example Configuration

Copy the control plane example from this Building Block:

```bash
cp -r examples/basic/* iac/dev/resources/
```

Update the copied files with your values:

**iac/dev/resources/parameters.auto.tfvars**:
```hcl
# Update these values for your deployment
shared_tags = {
  apms_id              = "12345"      # Your 5-digit APMS ID
  application_name     = "myapp"      # Your application name
  environment          = "dev"        # dev, tst, or prd
  organization_name    = "ent"        # Your organization (ent, phr, etc)
  cost_center          = "12345"      # Your cost center
  data_classification  = "Internal"   # Data classification level
}

vpc_id     = "vpc-0123456789abcdef0"  # Your cvs Shared VPC ID
k8s_version = "1.35"                  # Kubernetes version — see supported versions in variables.tf
region      = "us-east-1"              # AWS region (us-east-1, eu-central-1)
```

**iac/dev/resources/terraform.tf**:
```hcl
terraform {
  cloud {
    organization = "cvs"

    workspaces {
      name = "myapp-dev-Resources"  # Match your workspace name from Step 1
    }
  }

  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.23"
    }
  }
}
```

## Step 5: Deploy the Control Plane

1. **Commit Your Code**:
```bash
git add iac/dev/resources/
git commit -m "Add EKS control plane configuration for dev"
git push origin main
```

2. **Monitor in Terraform Cloud**:
   - Log into [Terraform Cloud](https://app.terraform.io)
   - Go to workspace `myapp-dev-Resources`
   - You'll see a run triggered automatically
   - Review the plan and approve

3. **Wait for Apply**: The control plane takes 10-15 minutes to deploy. You'll see:
   ```
   Apply complete! Resources added: 15
   ```

4. **Verify Control Plane** (optional):
```bash
# Get outputs
aws eks describe-cluster --name <cluster-name> --region us-east-1

# Verify API endpoint is accessible
kubectl cluster-info --context <cluster-arn>
```

## Step 6: Deploy the Data Plane

Now deploy worker nodes and controllers using the companion module.

1. **Add Data Plane Configuration**:
   Copy the example from [terraform-aws-EKSClusterResources/examples/basic/](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main/examples/basic) into `iac/dev/eks-cluster-resources/` in your IaC repository.

2. **Update Configuration** in `iac/dev/eks-cluster-resources/terraform.tf`:
```hcl
workspaces {
  name = "myapp-dev-EKS-Resources"  # Match your data plane workspace
}
```

3. **Update** `iac/dev/eks-cluster-resources/main.tf` with your values. The minimum configuration is shown below — Splunk, Wiz, and SecTools tokens are injected from TFC variable sets and must be declared but not hardcoded:
```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 5.0"

  tf_cluster_workspace    = "myapp-dev-Resources"   # your control plane workspace
  tf_cluster_organization = "cvs"

  size       = "medium"                  # xsmall | small | medium | large | xlarge
  namespaces = ["frontend", "backend"]
  hosted_zone = "ent.example.com"

  # Splunk tokens — injected from TFC variable set, declare in variables.tf
  splunk_hec_token_k8s_events  = var.splunk_hec_token_k8s_events
  splunk_hec_token_k8s_metrics = var.splunk_hec_token_k8s_metrics
  splunk_hec_token_k8s_objects = var.splunk_hec_token_k8s_objects

  # Wiz tokens — injected from TFC variable set, declare in variables.tf
  wiz_client_id        = var.wiz_client_id
  wiz_secret           = var.wiz_secret
  wiz_broker_client_id = var.wiz_broker_client_id
  wiz_broker_secret    = var.wiz_broker_secret

  shared_tags = local.shared_tags
}
```

> All Splunk, Wiz, and SecTools variables are **required** (non-nullable). They are provisioned automatically into your TFC workspace via variable sets when the workspace is created — you declare them in `variables.tf` but never set values in your `.tfvars` files.

4. **Commit and Push**:
```bash
git add iac/dev/eks-cluster-resources/
git commit -m "Add EKS data plane configuration for dev"
git push origin main
```

5. **Monitor Deployment**: 10-15 minutes for nodes, 5 minutes for controllers

## Step 7: Verify Your Cluster

Once deployment completes, verify everything works:

```bash
# Get cluster info
kubectl cluster-info

# Check nodes are ready
kubectl get nodes
# Expected: 3 worker nodes in Ready state

# Check system pods
kubectl get pods -n kube-system
# Expected: All pods Running

# Check controllers
kubectl get pods -n kube-system | grep -E "alb-ingress|autoscaler|external-dns"
```

Congratulations! You have a working Kubernetes cluster.

## Next Steps

1. **Deploy Your First Application**: See [terraform-aws-EKSClusterResources How-To Guides](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main/docs/how-to)
2. **Configure DNS**: Set up external-dns for automatic DNS management
3. **Enable Ingress**: Deploy ALB Ingress Controller for application access
4. **Deploy Monitoring**: Splunk and Wiz agents are pre-configured
5. **Upgrade Process**: Modify `k8s_version` in parameters.auto.tfvars and re-apply

## Troubleshooting

### Workspace Not Appearing
- Confirm Harness workflow completed successfully
- Verify you're in correct Terraform Cloud organization
- Check MyAccess group membership (may need to log out and back in)

### Apply Fails with Errors
- Search [KEDB](https://github.com/cvs/terraform-cvs-KEDB) for error message
- Contact cvs Cloud team with TFC run link

### Cluster Not Accessible
- Verify kubectl is configured for new cluster
- Ensure you're on cvs VPN or network
- Check security groups allow your IP

---

**Time to Complete**: 30-40 minutes  
**Total Cost**: ~$150/month for control plane + nodes  
**Next**: [Deploy data plane with terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)
