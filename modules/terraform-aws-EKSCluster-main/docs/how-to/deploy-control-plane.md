# How To: Deploy an EKS Control Plane

This guide covers deploying just the EKS control plane using this Building Block. The control plane is the Kubernetes API server, scheduler, and etcd - essentially the "brain" of your cluster.

**Time**: 15-20 minutes  
**Difficulty**: Intermediate  
**Next Step**: [Deploy data plane with terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)

## Prerequisites

- Terraform Cloud workspace already created (see [Getting Started](../tutorials/getting-started.md))
- GitHub repository with infrastructure-as-code
- Terraform files copied from `examples/basic/`
- AWS account access
- Required variables defined in `parameters.auto.tfvars`

## Step 1: Prepare Your Configuration Files

Copy the example configuration:

```bash
cp -r examples/basic/* iac/dev/resources/
cd iac/dev/resources/
```

You should now have:
- `main.tf` - EKSCluster module definition
- `providers.tf` - AWS provider configuration
- `terraform.tf` - Backend and version constraints
- `variables.tf` - Input variable definitions
- `parameters.auto.tfvars` - Your specific values
- `shared-tags.tf` - cvs tag validation
- `locals.tf` - Local value definitions
- `outputs.tf` - What gets exported to data plane

## Step 2: Customize Your Values

Edit `parameters.auto.tfvars` with your actual values:

```hcl
# Set your organization details
shared_tags = {
  apms_id              = "12345"          # Your 5-digit APMS ID
  application_name     = "myapp"          # Your app name
  environment          = "dev"            # dev, tst, prd
  organization_name    = "ent"            # Your org (ent, phr, etc)
  cost_center          = "12345"          # Your cost center
  data_classification  = "Internal"       # Internal, Confidential, Restricted
}

# AWS configuration
vpc_id      = "vpc-0123456789abcdef0"     # Your cvs Shared VPC ID
k8s_version = "1.30"                      # See supported versions
region      = "us-east-1"                 # Your AWS region
```

**Finding your VPC ID**: Ask your cloud team or check your AWS account.

**Supported Kubernetes versions**: See [README.md](../../README.md)

## Step 3: Configure Terraform Cloud Backend

Edit `terraform.tf` to point to your workspace:

```hcl
terraform {
  cloud {
    organization = "cvs"

    workspaces {
      name = "myapp-dev-Resources"  # Must match your actual workspace name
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

## Step 4: Verify Your Configuration Locally

Before pushing, validate everything locally:

```bash
# Initialize Terraform
terraform init

# Validate syntax
terraform validate
# Expected: Success! The configuration is valid.

# Format check
terraform fmt -check
# If it fails, fix with: terraform fmt -recursive

# Plan (preview what will be created)
terraform plan -out=tfplan
# Review the output - should show ~15 new resources for control plane
```

## Step 5: Commit and Push

```bash
git add iac/dev/resources/
git commit -m "Add EKS control plane configuration"
git push origin main
```

Terraform Cloud will automatically trigger a run.

## Step 6: Review and Approve in Terraform Cloud

1. **Log into [Terraform Cloud](https://app.terraform.io)**
2. **Go to workspace**: `myapp-dev-Resources`
3. **Review the plan**: 
   - Verify resources match your expectations
   - Check that security group rules are correct
   - Ensure cluster name follows cvs naming (REGION+APMS_ID)
4. **Click "Confirm & Apply"**

The apply will take 10-15 minutes. You'll see:

```
Apply complete! Resources added: 15

Outputs:

cluster_ca_cert = (sensitive)
cluster_endpoint = "https://xyz.eks.us-east-1.amazonaws.com"
cluster_name = "USVGA12345-EKS-D001"
oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks..."
```

## Step 7: Verify the Control Plane

Once apply completes, verify the cluster is healthy:

```bash
# Get cluster info
aws eks describe-cluster \
  --name USVGA12345-EKS-D001 \
  --region us-east-1

# Check status - should be "ACTIVE"
# Check endpoint - should be reachable from your network
# Check logging - should show 4 log groups enabled

# Test API access (if kubectl configured)
kubectl cluster-info
```

## Step 8: Capture Outputs for Data Plane

You'll need these outputs for the next step (deploying data plane):

```bash
# Get all outputs
terraform output

# Key outputs to note:
# - cluster_name (use in data plane workspace)
# - cluster_endpoint (Kubernetes API endpoint)
# - oidc_provider_arn (for IRSA setup)
# - node_security_group_id (nodes will use this)
```

Save these values - you'll reference them in the data plane workspace.

## What Got Created

Your control plane workspace created:

| Resource | Count | Purpose |
|----------|-------|---------|
| EKS Cluster | 1 | Kubernetes API server, etcd, scheduler |
| IAM Role | 1 | Cluster service role |
| OIDC Provider | 1 | For IRSA (IAM Roles for Service Accounts) |
| Security Groups | 2 | Cluster + node communication |
| KMS Key | 0 | Uses cvs's TEC-EKS key (pre-existing) |
| CloudWatch Log Groups | 1 | API, audit, authenticator, scheduler logs |
| Network Interfaces | 3 | Control plane endpoints in 3 AZs |

**What's NOT created**: Worker nodes, controllers, networking - that's the data plane's job.

## Troubleshooting

For a searchable database of known errors and resolutions specific to cvs Terraform modules and EKS, see the **[Known Error Database (KEDB)](https://github.com/cvs/terraform-cvs-KEDB)**. It is maintained by the community and grows as new issues are encountered and resolved.

### Apply fails: "VPC not found"
- Check `vpc_id` in parameters.auto.tfvars
- Verify you're using the correct cvs Shared VPC
- Contact your cloud team for the right VPC ID

### Apply fails: "Cluster already exists"
- Another workspace might be trying to create the same cluster
- Check cluster naming uniqueness
- Use a different APMS_ID or application_name

### API endpoint not accessible
- You must be on cvs VPN or network
- API endpoints are private (not accessible from internet)
- Check security group allows your network

### "OIDC provider creation failed"
- Usually temporary AWS API issue
- Reapply the configuration
- If persistent, contact AWS support

### Unsupported block type "control_plane_scaling_config"
- Your AWS provider version is below 6.23 — see [KEDB article](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-unsupported-block-type-control-plane-scaling-config.md)

### Pod Identity Agent IPv6 bind error after upgrade
- Occurs on IPv4-only clusters upgrading to K8s 1.32+ — see [KEDB article](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-pod-identity-agent-ipv6-bind-error.md)

## Next Steps

1. **Deploy Data Plane**: Use [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) with your control plane outputs
2. **Upgrade**: Modify `k8s_version` in parameters.auto.tfvars and re-apply

## Common Customizations

### Add webhook ports
Add entries to `node_security_group_additional_rules` in parameters.auto.tfvars

### Change Kubernetes version
Edit `k8s_version` in parameters.auto.tfvars and re-apply

### Enable additional logging
Add `cluster_enabled_log_types` to your module configuration

---

**Time to Complete**: 15-20 minutes  
**Cost**: ~$70/month for control plane  
**Next**: [Deploy data plane with terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)
