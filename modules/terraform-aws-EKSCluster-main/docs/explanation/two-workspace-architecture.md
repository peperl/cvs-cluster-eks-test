# Two-Workspace Architecture: Control Plane vs Data Plane

## The Problem This Solves

When deploying Kubernetes, you need to manage two very different infrastructure concerns: the control plane (API server, etcd) and the data plane (worker nodes, networking). These have different:

- **Life cycles**: Control plane updates happen less frequently; nodes scale up/down regularly
- **Blast radius**: Control plane changes affect all workloads; node changes are isolated
- **Operational concerns**: Control plane needs cluster-wide configuration; data plane is application-focused
- **Team responsibilities**: Platform teams manage control planes; application teams manage data planes

Trying to manage both in one Terraform workspace creates coupling, longer apply times, and higher risk.

## The Two-Workspace Solution

cvs EKS uses a **two-workspace pattern** that separates these concerns:

```
┌──────────────────────────┐
│  Workspace 1             │
│  Control Plane           │
│  (EKSCluster BB)         │
├──────────────────────────┤
│ • EKS API Server         │
│ • etcd                   │
│ • OIDC Provider (IRSA)   │
│ • KMS Encryption         │
│ • CloudWatch Logs        │
│ • Node Security Group    │
│                          │
│ Outputs:                 │
│ • cluster_name           │
│ • cluster_endpoint       │
│ • oidc_provider_arn      │
│ • node_security_group_id │
└──────────────────────────┘
           ↓ (tfe_outputs)
┌──────────────────────────┐
│  Workspace 2             │
│  Data Plane              │
│  (EKSClusterResources BB)│
├──────────────────────────┤
│ • Managed Node Groups    │
│ • Worker Nodes           │
│ • CSI Drivers (EBS, EFS) │
│ • Kubernetes Controllers │
│ • Monitoring Agents      │
│ • Namespaces & RBAC      │
│ • Ingress Configuration  │
└──────────────────────────┘
           ↓
   Complete Cluster
```

## Key Differences

| Aspect | Control Plane | Data Plane |
|--------|---------------|-----------|
| **Managed By** | AWS EKS (fully managed) | You (via terraform-aws-EKSClusterResources) |
| **Frequency of Changes** | Infrequent (upgrades every few months) | Frequent (scaling, config changes) |
| **Impact of Changes** | Affects all pods (downtime risk) | Affects only new pods (safer) |
| **Time to Apply** | ~15 minutes | ~15 minutes |
| **Scaling** | Does not scale (3 copies always) | Scales with demand (auto-scaling) |
| **Team Ownership** | Platform/Cloud team | Application team |
| **Module** | terraform-aws-EKSCluster (this) | terraform-aws-EKSClusterResources |

## Why This Matters

### Problem 1: Blast Radius
If control plane and data plane are in one workspace, a mistake in node configuration could cause the control plane to be destroyed.

**With two workspaces**: Node configuration changes don't touch control plane resources.

### Problem 2: Apply Time
Applying both together takes ~30 minutes. If something fails halfway through, you're in an incomplete state.

**With two workspaces**: Control plane applies in 15 mins, data plane in 15 mins. If data plane fails, control plane is already stable.

### Problem 3: Team Separation
Platform teams should manage infrastructure standards (control plane). Application teams should manage their own workloads (data plane).

**With two workspaces**: Clear separation of concerns. Platform team owns control plane workspace; application team owns data plane workspace.

### Problem 4: Scaling and Updates
When you need to update nodes, you shouldn't have to worry about control plane state.

**With two workspaces**: You can update node configuration without touching control plane.

## How It Works

### Phase 1: Control Plane Deployment

```bash
# In workspace: myapp-dev-Resources
cd iac/dev/resources/
terraform init
terraform apply
# Creates EKS control plane
# Outputs: cluster_name, cluster_endpoint, oidc_provider_arn, etc.
```

The control plane is now live and waiting for nodes.

### Phase 2: Data Plane Deployment

```bash
# In workspace: myapp-dev-EKS-Resources
cd iac/dev/eks-cluster-resources/
terraform init
terraform apply
# Data plane reads control plane outputs via tfe_outputs data source
# Creates nodes, controllers, monitoring
```

The data plane connects to the control plane and completes the cluster.

### The Link: tfe_outputs Data Source

Data plane workspace reads control plane outputs using Terraform Cloud's `tfe_outputs` data source:

```hcl
# In data plane workspace
data "tfe_outputs" "control_plane" {
  organization = "cvs"
  workspace    = "myapp-dev-Resources"  # Workspace 1
}

# Use outputs from control plane
resource "aws_eks_node_group" "workers" {
  cluster_name    = data.tfe_outputs.control_plane.values.cluster_name
  cluster_version = data.tfe_outputs.control_plane.values.cluster_version
  # ...
}
```

This creates an explicit dependency: data plane always references control plane, but control plane doesn't know about data plane.

## Deployment Sequence

```
Developer pushes code to GitHub
        ↓
[Workspace 1: Control Plane]
  git trigger → terraform plan → review → terraform apply
        ↓ (15 min)
  Control plane created
  Outputs published to Terraform Cloud
        ↓
[Workspace 2: Data Plane]
  Manual trigger OR auto-trigger → reads control plane outputs
  terraform plan → review → terraform apply
        ↓ (15 min)
  Data plane created, connects to control plane
        ↓
Complete Kubernetes cluster ready for applications
```

## Workspace Naming Convention

Following cvs standards:

**Control Plane**: `<app>-<env>-Resources`
- Example: `myapp-dev-Resources`, `myapp-prd-Resources`

**Data Plane**: `<app>-<env>-EKS-Resources`
- Example: `myapp-dev-EKS-Resources`, `myapp-prd-EKS-Resources`

This naming makes it immediately clear which workspace does what.

## Benefits in Practice

### Scenario 1: Updating Node Configuration
Application team wants to increase node count from 3 to 5:
- Only data plane workspace is affected
- Control plane remains untouched
- Apply time: ~10 minutes
- Risk: Low (nodes are disposable)

### Scenario 2: Upgrading Kubernetes Version
Platform team wants to upgrade from 1.29 to 1.30:
- Updates control plane workspace
- Data plane automatically uses new version
- Can be done independently, with testing in between
- Controlled rollout: dev → tst → prd

### Scenario 3: Adding a New Kubernetes Controller
Application team needs ALB Ingress Controller:
- Only data plane workspace is affected
- Control plane stays stable
- Easy to test, easy to rollback
- No control plane downtime

### Scenario 4: Disaster Recovery
Your cluster has issues:
- Recreate control plane: 15 minutes
- Recreate data plane: 15 minutes
- Clear separation means debugging is easier
- You know exactly where the problem is

## Migration Path

If you have a single-workspace EKS setup:

1. Create control plane workspace with this Building Block (EKSCluster)
2. Migrate control plane state to new workspace
3. Create data plane workspace with EKSClusterResources
4. Migrate data plane state to new workspace
5. Test connectivity
6. Delete old single workspace

Contact cvs Cloud team for help with migration.

## Limitations and Tradeoffs

**Tradeoff 1**: You must manage two workspaces instead of one.
- **Benefit**: Cleaner separation, lower risk, easier troubleshooting

**Tradeoff 2**: You must understand the dependency (control plane outputs).
- **Benefit**: Clear ownership, easier team coordination

**Tradeoff 3**: Applying takes ~30 minutes total (two phases).
- **Benefit**: Faster feedback loops, earlier error detection, ability to fix phase 1 before phase 2

## When to Use This Pattern

✅ **Use this pattern when**:
- Deploying to cvs AWS accounts
- Building production Kubernetes clusters
- Multiple teams need cluster access
- You need clear separation of platform and application concerns

❌ **Don't use this pattern when**:
- Learning Kubernetes locally
- Quick prototyping (single dev machine)
- Single-person projects where separation doesn't matter

For cvs use cases, this pattern is **strongly recommended** and is what this Building Block is designed for.

---

**Related**: [Getting Started Tutorial](../tutorials/getting-started.md) | [Deploy Control Plane How-To](../how-to/deploy-control-plane.md) | [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources)
