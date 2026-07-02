# EKS Platform Versions Reference

## Overview

Amazon EKS platform versions represent the capabilities of the EKS cluster control plane, including enabled Kubernetes API server flags and current Kubernetes patch versions. This reference provides essential information for cluster upgrade planning and version management.

## Platform Version Behavior

### Automatic Updates
- EKS automatically upgrades clusters to the latest platform version for their Kubernetes minor version
- Platform version updates are rolled out incrementally and do not cause service interruptions
- New clusters are always created with the latest available platform version

### Version Independence
- Platform versions for different Kubernetes minor versions are independent
- Each Kubernetes minor version starts at platform version `eks.1`
- Platform version numbers increment independently per Kubernetes version

## Current Supported Versions

### Kubernetes 1.34 (Latest)
- **Current Platform Version**: `eks.9` (as of November 2025)
- **AMI Support**: Bottlerocket, AL2023 only
- **Key Features**: 
  - Containerd 2.1
  - Dynamic Resource Allocation (GA)
  - VolumeAttributesClass (GA)

### Kubernetes 1.33
- **Current Platform Version**: `eks.23` (as of November 2025)  
- **AMI Support**: Bottlerocket, AL2023 only
- **Key Features**:
  - In-Place Pod Resource Resize (Beta)
  - Sidecar Containers (Stable)
  - EFA support in default security groups

### Kubernetes 1.32
- **Current Platform Version**: `eks.30` (as of November 2025)
- **AMI Support**: Bottlerocket, AL2023, AL2 (last version for AL2)
- **Key Features**:
  - Memory Manager (GA)
  - PVC automatic cleanup for StatefulSets
  - Anonymous authentication restrictions

## AL2023 Support

Amazon Linux 2023 (AL2023) AMIs are supported by AWS EKS from Kubernetes 1.32+, but are **not yet supported by this module**. The `ami_type` validation currently accepts:
- `BOTTLEROCKET_x86_64`, `BOTTLEROCKET_ARM_64`, `BOTTLEROCKET_x86_64_NVIDIA`, `BOTTLEROCKET_ARM_64_NVIDIA`
- `CUSTOM` (for Golden AMI / AL2 via SSM, K8s < 1.32)

AL2023 support is planned for a future release. Until then, use Bottlerocket AMIs for K8s 1.32+.

## AMI Compatibility Matrix (AWS EKS)

| Kubernetes Version | AL2 (Golden AMI) | AL2023 | Bottlerocket |
|-------------------|------------------|---------|--------------|
| 1.34              | ❌ Not supported | ✅ Supported | ✅ Supported |
| 1.33              | ❌ Not supported | ✅ Supported | ✅ Supported |
| 1.32              | ✅ Last supported | ✅ Supported | ✅ Supported |
| 1.31 and below    | ✅ Supported | ✅ Supported | ❌ Not supported |

## Upgrade Planning

### Version Constraints
- Clusters can be upgraded to any supported Kubernetes version
- Node groups must be within N-1 of control plane version
- Platform versions upgrade automatically with Kubernetes version changes

### Breaking Changes by Version

#### Kubernetes 1.33+
- **AL2 AMI Deprecation**: Amazon Linux 2 AMIs no longer released
- **Migration Required**: Must use AL2023 or Bottlerocket AMIs

#### Kubernetes 1.32
- **FlowSchema API Removal**: `flowcontrol.apiserver.k8s.io/v1beta3` removed
- **ServiceAccount Annotation Deprecation**: `kubernetes.io/enforce-mountable-secrets`
- **Anonymous Auth Changes**: Restricted to health check endpoints only

### Upgrade Process
1. **Review Release Notes**: Check platform-specific changes and breaking changes
2. **Update AMI Strategy**: Ensure compatible AMI types for target version
3. **Test Compatibility**: Validate applications against new Kubernetes features
4. **Upgrade Control Plane**: EKS handles platform version updates automatically
5. **Upgrade Node Groups**: Update to compatible AMI versions

## Monitoring Platform Versions

### Check Current Version
```bash
# Get current platform version
aws eks describe-cluster --name <cluster-name> --query cluster.platformVersion

# Example output: "eks.30"
```

### Platform Version Lag
If your cluster is more than two platform versions behind current, investigate potential blocking issues:
- Cluster configuration problems
- Network connectivity issues  
- IAM permission problems

## References

- **AWS Documentation**: [EKS Platform Versions](https://docs.aws.amazon.com/eks/latest/userguide/platform-versions.html)
- **Kubernetes Release Notes**: [Standard Support Versions](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions-standard.html)
- **AMI Deprecation Guide**: [AL2 to AL2023 Migration](https://docs.aws.amazon.com/eks/latest/userguide/al2023.html)
