# Upgrading EKSCluster Building Block from v4.x to v5.x

## Overview

Version 5.0.0 of the EKSCluster Building Block introduces **EKS-managed addons** for core Kubernetes components including kube-proxy. This guide explains the upgrade process and what to expect.

## Key Changes in v5.0.0+

| Component | v4.x | v5.x | Impact |
|-----------|------|------|--------|
| **kube-proxy** | Self-managed DaemonSet | EKS-managed addon | ✅ No action needed |
| **Pod Identity Agent** | Manual setup | EKS-managed addon | ✅ Automatic management |
| **Addon Conflict Resolution** | N/A | Enabled (OVERWRITE) | ✅ Handles pre-existing resources |

## Pre-Upgrade Checklist

Before upgrading, verify:

- [ ] Cluster is healthy: `kubectl cluster-info` returns no errors
- [ ] All nodes are ready: `kubectl get nodes` shows all nodes as "Ready"
- [ ] No pending pods: `kubectl get pods -A --field-selector=status.phase=Pending` returns nothing
- [ ] Cluster version is supported: Check [AWS EKS release calendar](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html)

## Upgrade Steps

### Step 1: Update Module Version

In your Terraform configuration, update the EKSCluster Building Block version:

**Before (v4.x)**:
```hcl
module "eks_cluster" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 4.1"  # <- Change this

  k8s_version = "1.28"
  vpc_id      = module.vpc_data.id
  shared_tags = local.shared_tags
}
```

**After (v5.x)**:
```hcl
module "eks_cluster" {
  source  = "app.terraform.io/cvs/EKSCluster/aws"
  version = "~> 5.0"  # <- Updated version

  k8s_version = "1.30"  # Optional: Also update cluster version if supported
  vpc_id      = module.vpc_data.id
  shared_tags = local.shared_tags
}
```

### Step 2: Refresh Module Cache

Download the new module version:

```bash
cd your-workspace
terraform init -upgrade
```

You should see:
```
Upgrading terraform-aws-EKSCluster from version 4.1.x to 5.0.x
```

### Step 3: Review Plan

Review what Terraform will change:

```bash
terraform plan
```

**Expected in the plan**:
- `module.eks_cluster.module.eks.aws_eks_addon["kube-proxy"]` - will be created
- `module.eks_cluster.module.eks.aws_eks_addon["eks-pod-identity-agent"]` - may be created
- Other resources may show minimal changes (tagging updates, etc.)

### Step 4: Apply Upgrade

Apply the changes:

```bash
terraform apply
```

**Expected behavior**:
- Addon creation begins (may take 2-5 minutes)
- EKS detects pre-existing kube-proxy resources
- EKS replaces them with managed addon version (OVERWRITE strategy)
- Kube-proxy DaemonSet rolling update begins (1-2 minutes)
- All nodes updated with managed kube-proxy
- Apply completes successfully

### Step 5: Verify Upgrade

After apply succeeds, verify the upgrade:

```bash
# Check that addons are healthy
kubectl get daemonset kube-proxy -n kube-system
# Expected: All pods running and ready

# Check addon status in EKS
aws eks describe-addon \
  --cluster-name YOUR_CLUSTER_NAME \
  --addon-name kube-proxy \
  --region YOUR_REGION

# Expected output includes: "status": "ACTIVE", "health": {"issues": []}

# Check cluster health
kubectl cluster-info
kubectl get nodes
kubectl get pods -A
```

## What Happens During Upgrade

### The Conflict Resolution Process

When you apply v5.0.0 to an existing cluster:

1. **Detection Phase**
   - Terraform creates `aws_eks_addon` resource for kube-proxy
   - EKS addon service checks if kube-proxy resources already exist
   - Finds pre-existing DaemonSet and ConfigMap from v4.x

2. **Conflict Resolution Phase**
   - Default behavior: Fail with conflict error
   - **New in v5.0.1+**: Use OVERWRITE strategy
   - EKS replaces pre-existing resources with managed addon version

3. **Migration Phase**
   - EKS replaces the DaemonSet with managed version
   - Rolling update strategy: one node at a time
   - Old kube-proxy pods terminated, new ones created
   - Network connectivity maintained throughout

4. **Completion Phase**
   - All nodes running managed kube-proxy
   - EKS addon shows status ACTIVE
   - Terraform apply succeeds

### Expected Changes

During upgrade, expect:

- **kube-proxy image**: Updated to latest stable version compatible with cluster version
- **kube-proxy configuration**: Reset to AWS-managed defaults
- **DaemonSet disruption**: Brief rolling update (1-2 minutes)
- **Network interruption**: None (rolling update maintains connectivity)

### What Gets Replaced

If you manually customized kube-proxy in v4.x:

- **ConfigMap**: Reset to AWS defaults (custom settings lost)
- **DaemonSet**: Replaced with EKS-managed version
- **Resource requests**: May change based on AWS recommendations
- **Image**: Upgraded to latest stable version

## Rollback Procedure

If you need to rollback to v4.x after upgrading:

**⚠️ Warning**: Rollback is complex and may require manual cluster remediation. Only rollback if critical issues occur.

### Rollback Steps

1. **Update module version back**:
   ```hcl
   version = "~> 4.1"
   ```

2. **Refresh and plan**:
   ```bash
   terraform init -upgrade
   terraform plan
   ```

3. **Apply rollback** (may require manual cleanup):
   ```bash
   terraform apply
   ```

**Potential issues**:
- Addon may remain in cluster (EKS doesn't delete when removing from Terraform)
- Manual addon deletion may be required: `aws eks delete-addon`
- Kube-proxy DaemonSet may need recreation

## Troubleshooting

### Apply Fails with "CREATE_FAILED"

**Symptom**:
```
Error: waiting for EKS Add-On (CLUSTER:kube-proxy) create: unexpected state 'CREATE_FAILED'
```

**Cause**: Pre-existing kube-proxy resources conflicting with addon creation

**Solution**:
- Ensure you're using v5.0.1 or later: `grep version terraform.tf`
- Run `terraform init -upgrade` to get latest version
- Re-apply: `terraform apply`

### Apply Fails with Timeout

**Symptom**:
```
Error: waiting for EKS Add-On to create: timeout
```

**Cause**: Addon creation taking longer than expected (usually due to large clusters)

**Solution**:
- Wait 5 minutes and retry apply
- Check addon status: `aws eks describe-addon ...`
- If status is CREATING, wait for it to complete

### Cluster Becomes Unresponsive

**Symptom**: Cannot connect to cluster during or after upgrade

**Cause**: Rare issue during kube-proxy DaemonSet update

**Solution**:
- Wait 2-3 minutes (rolling update may still be in progress)
- Verify nodes are healthy: `aws ec2 describe-instance-status`
- Check EKS addon status
- If persistent, contact cvs TFC support with TFC run link

## FAQ

### Q: Will this cause downtime?

**A**: No. The upgrade uses a rolling update strategy that maintains connectivity.

### Q: Can I customize kube-proxy after upgrade?

**A**: Not recommended. kube-proxy customizations will be overwritten on next Terraform apply. If customization is needed, contact [@cvs/TFBuildingBlockDevs](https://github.com/orgs/cvs/teams/tfbuildingblockdevs).

### Q: What if I have multiple clusters?

**A**: Upgrade one cluster at a time. Test in dev/staging first, then production.

### Q: Can I skip v5.0.0 and go directly to v5.0.1+?

**A**: Yes. You can upgrade from v4.x directly to v5.0.1 or later. The conflict resolution is included.

### Q: What about other addons?

**A**: The `eks-pod-identity-agent` addon is also managed in v5.x. It uses the same conflict resolution strategy.

## Related Documentation

- **[KEDB Article: EKS Addon kube-proxy Conflict](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/terraform-aws/eks-addon-kube-proxy-conflict-on-upgrade.md)** - Detailed troubleshooting
- **[ADR-001: Kube-proxy Conflict Resolution](./ADRs/ADR-001-kube-proxy-conflict-resolution.md)** - Design decision and rationale
- **[AWS EKS Addons Documentation](https://docs.aws.amazon.com/eks/latest/userguide/managing-add-ons.html)** - AWS official docs
- **[EKSCluster Building Block](https://github.com/cvs/terraform-aws-EKSCluster)** - Source repository

## Support

If you encounter issues during upgrade:

1. **Search [KEDB](https://github.com/cvs/terraform-cvs-KEDB)** for your error
2. **Check [GitHub Issues](https://github.com/cvs/terraform-aws-EKSCluster/issues)** for similar problems
3. **Contact [@cvs/TFBuildingBlockDevs](https://github.com/orgs/cvs/teams/tfbuildingblockdevs)** with:
   - Cluster name
   - Current and target versions
   - TFC run link
   - Full error message

---

**Last Updated**: 2026-03-03  
**Applies To**: EKSCluster Building Block v5.0.1+
