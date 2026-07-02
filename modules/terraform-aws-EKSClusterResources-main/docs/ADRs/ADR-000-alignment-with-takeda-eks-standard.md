# ADR-000: Alignment with cvs EKS Standard

## Status

Accepted

## Date

2024-12-10

## Context

cvs Enterprise Cloud (TEC) has established a comprehensive standard for Amazon Elastic Kubernetes Service (EKS) deployments within the organization. This standard, documented as TPMS-00984 (cvs EKS Service Standard v2, approved 2022-07-25), defines the architectural, security, operational, and compliance requirements that all EKS implementations must follow across cvs's AWS environments.

The standard addresses critical aspects of EKS deployment:

1. **Responsibility Models**: Clear delineation between Mode 1 (Infrastructure Operations-supported) and Mode 2 (self-service) operational models
2. **Security Requirements**: Mandatory private API endpoints, KMS encryption, CIS Amazon EKS Benchmark compliance, and RBAC controls
3. **Network Architecture**: Dedicated EKS subnets (100.64.64.0/18 CIDR), ALB-based ingress, external-dns integration for Route53
4. **Operational Standards**: Monitoring integration (Splunk, Wiz, AppDynamics), Golden AMI patching cycles, and high availability configurations
5. **Cost Optimization**: Guidance on spot instance usage, cluster sizing, and extended Kubernetes version support implications

Without a standardized approach, individual teams would:
- Implement inconsistent security controls, increasing organizational risk
- Deploy non-compliant configurations requiring costly remediation
- Lack integration with enterprise monitoring and security tooling
- Create operational silos that are difficult to support and maintain
- Fail to leverage cvs-specific optimizations and lessons learned

## Decision

The **terraform-aws-EKSCluster** and **terraform-aws-EKSClusterResources** Terraform Building Blocks are architected as the official implementation of the cvs EKS Service Standard (TPMS-00984). These modules codify all mandatory requirements from the standard and provide opinionated defaults for recommended practices.

### Implementation Scope

#### terraform-aws-EKSCluster (Control Plane Module)

This module implements control plane requirements from the standard:

- **Cluster Configuration**: EKS cluster provisioning with cvs naming conventions
- **Network Security**: Private API endpoint enforcement, security group controls
- **Encryption**: KMS-based etcd encryption using TEC-EKS customer managed keys
- **Authentication**: OIDC provider configuration for IRSA (IAM Roles for Service Accounts)
- **Access Control**: EKS Access Entries mapping AWS Permission Sets to Kubernetes RBAC groups per the standard's capability matrix
- **High Availability**: Multi-AZ control plane deployment across TEC-supported regions

#### terraform-aws-EKSClusterResources (Data Plane Module)

This module implements data plane and operational components required by the standard:

- **Managed Node Groups**: Golden AMI-based worker nodes with support for both t-shirt sizing (xsmall/small/medium/large/xlarge) and custom configurations
- **Network Configuration**: VPC CNI with custom networking for 100.64.64.0/18 EKS subnets
- **Storage Drivers**: EBS CSI, EFS CSI, S3 CSI, and Secrets Manager CSI driver integration
- **Ingress Control**: AWS Load Balancer Controller for ALB/NLB provisioning
- **DNS Integration**: external-dns for automatic Route53 record management in tec-cpe-shs-prd hosted zones
- **Autoscaling**: Kubernetes Cluster Autoscaler with auto-discovery of tagged ASGs
- **Monitoring Stack**:
  - Splunk OpenTelemetry Collector (Tier 1 - automatic)
  - AppDynamics ClusterAgent (Tier 2 - optional)
  - Kubernetes Metrics Server
- **Security Integration**: Wiz Connect for Kubernetes cluster scanning
- **RBAC Templates**: Pre-configured Kubernetes groups aligned with AWS Permission Set mappings

### Architectural Decisions

1. **Two-Workspace Topology**: The control plane (EKSCluster) and data plane (EKSClusterResources) are separated into distinct Terraform Cloud workspaces to address the Kubernetes provider bootstrap problem and reduce blast radius for frequent resource changes.

2. **Opinionated Defaults**: The modules provide sensible defaults that comply with the standard while allowing override for legitimate use cases documented in the standard (e.g., custom node group sizing, optional components).

3. **Version Management**: The modules are released in lock-step with Golden AMI releases and tested Kubernetes versions, ensuring compatibility with cvs's patching lifecycle.

4. **Security-First**: All non-compliant configurations are blocked at the module level (e.g., public API endpoints cannot be enabled, non-TEC KMS keys cannot be used).

5. **Integration by Default**: Enterprise integrations (Splunk, Wiz) are enabled automatically to ensure coverage from day one.

## Consequences

### Positive

1. **Guaranteed Compliance**: All clusters deployed using these modules automatically satisfy TPMS-00984 requirements, passing audits and security reviews without additional remediation work.

2. **Reduced Time to Production**: Teams can deploy production-ready EKS clusters without deep expertise in Kubernetes security, networking, or AWS integration patterns.

3. **Consistent Operations**: Standardized monitoring, logging, and security tooling integration enables centralized visibility and support.

4. **Cost Efficiency**: Built-in optimizations (spot instance support, cluster autoscaling, right-sized defaults) reduce infrastructure costs while maintaining reliability.

5. **Simplified Maintenance**: Centralized module updates propagate security patches, Kubernetes upgrades, and best practice improvements to all consuming teams through version bumps.

6. **Cross-Team Collaboration**: Shared vocabulary and architecture patterns enable knowledge transfer and support across Mode 1 and Mode 2 teams.

### Negative

1. **Limited Flexibility**: Teams with edge cases requiring non-standard configurations may need to engage AIDE Architecture for exceptions or module enhancements.

2. **Module Dependency**: Teams must wait for module releases to adopt new EKS features or Kubernetes versions rather than consuming AWS resources directly.

3. **Learning Curve**: Teams must understand the two-workspace topology and module abstraction layer rather than working directly with AWS EKS Terraform resources.

4. **Version Coupling**: Upgrading modules may require coordinated changes across both control plane and data plane workspaces, increasing change management complexity.

### Mitigation Strategies

- **Exception Process**: AIDE Architecture consultation process (per RACI matrix) for legitimate deviations from the standard
- **Rapid Releases**: Commitment to release new module versions within 30 days of Golden AMI availability and critical Kubernetes security patches
- **Comprehensive Documentation**: Diataxis-style documentation (tutorials, how-to guides, reference, explanation) reduces onboarding time and answers common questions
- **Example Repositories**: Maintained reference implementations (terraform-eks-*) demonstrate real-world usage patterns across various scenarios

## References

- [cvs EKS Service Standard v2 (TPMS-00984)](../reference/cvs-eks-standard.md)
- [terraform-aws-EKSCluster Repository](https://github.com/cvs/terraform-aws-EKSCluster)
- [terraform-aws-EKSClusterResources Repository](https://github.com/cvs/terraform-aws-EKSClusterResources)
- [AIDE AWS Services Naming Conventions](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions)
- [New TFC Project IaC Pipeline](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)
- [CIS Amazon EKS Benchmark](https://cvs-quality.veevavault.com/ui/#permalink=V19000000010086)

## Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2024-12-10 | AIDE Engineering | Initial ADR documenting alignment with TPMS-00984 |
