# cvs EKS Service Standard

| **AWS Service Standard** | **EKS** |
|---|---|
| Version | 2 |
| Status | Approved |
| Publication Date | 2022/07/25 |
| Public Cloud Platform | AWS<br>Azure<br>Google |
| cvs Cloud Support | TEC AWS Global<br>TEC AWS China |
| TPMS-ID | TPMS-00984 |
| TRM Category | Infrastructure – Hosting & On-Premise >> Computers >> Servers |

---

## Table of Contents

1. [Terminology](#terminology)
2. [RBAC Capability Matrix](#rbac-capability-matrix)
3. [Service Overview](#service-overview)
   - [What is EKS?](#what-is-eks)
   - [Use Cases](#use-cases)
   - [Responsibility Model - Mode 1](#responsibility-model---mode-1)
   - [Responsibility Model - Mode 2](#responsibility-model---mode-2)
   - [RACI Matrix for Mode 2 Teams by Activities](#raci-matrix-for-mode-2-teams-by-activities)
4. [Build / Configuration Guidance](#build--configuration-guidance)
   - [Conventions](#conventions)
   - [Network](#network)
   - [Security](#security)
   - [Operations](#operations)
   - [Resiliency](#resiliency)
5. [Design / Well-Architected Guidance](#design--well-architected-guidance)
   - [Security](#security-1)
   - [Reliability](#reliability)
   - [Performance](#performance)
   - [Cost Optimization](#cost-optimization)
   - [Operational Excellence](#operational-excellence)
6. [Link to Sample Terraform Templates](#link-to-sample-terraform-templates)

---

## Terminology

- **ASG** - Auto Scaling Group
- **EKS** - Elastic Kubernetes Service
- **IRSA** - IAM Roles for Service Accounts
- **TPMS** - Technology ID reference from LeanIX
- **TRM** - cvs Technology Reference Model
- **TEC** - cvs Enterprise Cloud
- **k8s** - Kubernetes
- **ALB** - Application Load Balancer

---

## RBAC Capability Matrix

The following table defines the relationship between AWS Permission Sets, IAM EKS Actions, AWS Account types, and Kubernetes RBAC groups:

| **AWS Permission Set** | **AWS IAM EKS Actions** | **AWS Account type** | **Kubernetes RBAC group** |
|---|---|---|---|
| `AdministratorAccess` | `[ "eks:*" ]` | DEV/TST/PRD | TEC-Administrators |
| `_MasterAdmin` | `[ "eks:*" ]` | DEV/TST/PRD | TEC-Administrators |
| `_Developer-Dev` | `[ "eks:*" ]` | DEV | TEC-Administrators |
| `_TECAdmin-Dev` | `[ "eks:*" ]` | DEV | TEC-Administrators |
| `_TECAdmin-TestProd` | `[ "eks:*" ]` | TST/PRD | TEC-Administrators |
| `_Developer-TestProd` | `[ "eks:DescribeNodegroup", "eks:ListNodegroups", "eks:DescribeCluster", "eks:ListClusters", "eks:AccessKubernetesApi", "ssm:GetParameter", "eks:ListUpdates", "eks:ListFargateProfiles", "eks:ListIdentityProviderConfigs", "eks:ListAddons", "eks:DescribeAddonVersions", "aps:ListScrapers" ]` | TST/PRD | eks-console-dashboard-full-access-group<br>application:admins |
| `_PlatformOps-Dev` | `[ "eks:*" ]` | DEV | TEC-Administrators |
| `_PlatformOps-TestProd` | `[ "eks:*" ]` | TST/PRD | TEC-Administrators |

---

## Service Overview

### What is EKS?

Amazon EKS is a managed service that makes it easy for you to run Kubernetes on AWS without installing and operating your own Kubernetes control plane or worker nodes.

Kubernetes is an open-source container orchestration system allowing you to deploy and manage containerized applications at scale. Kubernetes arranges containers into logical groupings for management and discoverability, then launches them onto clusters of Amazon Elastic Compute Cloud (Amazon EC2) instances. Using Kubernetes, you can run containerized applications including microservices, batch processing workers, and platforms as a service (PaaS) using the same toolset on premises and in the cloud.

Amazon EKS provisions and scales the Kubernetes control plane, including the application programming interface (API) servers and backend persistence layer, across multiple AWS Availability Zones (AZs) for high availability and fault tolerance. Amazon EKS automatically detects and replaces unhealthy control plane nodes and patches the control plane.

### Use Cases

- Create applications that automatically scale up and down and run in a highly available configuration across multiple Availability Zones (AZs) with out-of-the-box networking and security integrations.
- Orchestrating container deployment and management.

### Responsibility Model - Mode 1

Currently, Infrastructure Operations team does not provide support for EKS clusters deployed by application teams operating in Mode 1 (*), including patching and monitoring activities. To perform such operational activities and ensure continuous compliance to policies for EKS clusters, application teams should consider insourcing a team with ICSS.

(*) A Mode 1 team (referenced as **Product Team** in the RACI) relies on other party (i.e. service, contractors, or vendors) for the installation and configuration of their applications. They also engage with the Infrastructure Service Delivery team to design and deploy TEC AWS infrastructure, including EKS clusters.

#### RACI Matrix - Mode 1

| | **Product Team** | **CSE** | **UAMS** | **AIDE Architecture** | **AIDE Engineering** | **AIDE Cloud Operations** | **C&DT** | **Amazon** |
|---|---|---|---|---|---|---|---|---|
| **Responsible** | (*) Deploy the containerized products, controllers, helm charts, k8s manifests to the cluster.<br><br>(*) Creates GitHub repository for CI/CD, JFrog Artifactory Repository for container images.<br><br>* It is assumed product teams will engage with the vendor, or with a 3rd party contractor | Deploy EKS cluster and the embedded internal resources within the EKSClusterResources Building Block.<br><br>Work with product teams, vendor, and possibly a third-party contractor to upgrade the k8s version (control-plane and worker nodes). | React to application and cluster health alerts by collaborating with Product Teams. (currently not offered) | | Release Golden AMI (updates, patches, etc).<br><br>Build and maintain Terraform Building Block for EKSCluster and EKSClusterResources. | Monitors AWS announcements, release notes for EKS, and notifies Product Teams.<br><br>Open case with AWS Support as needed during incidents.<br><br>* Patching of the EC2 managed nodes (through AMI releases). (currently not offered) | Propose security hardening standard. | Releasing new EKS [platform versions](https://docs.aws.amazon.com/eks/latest/userguide/platform-versions.html) and applying them automatically for the control plane nodes. |
| **Accountable** | Work with UAMS and the vendor upon issues with the application.<br><br>Work with Cloud Operations and potentially with the vendor upon issues with the cluster.<br><br>Implement security stack (items which can't be done in the Terraform module). | | | Defining default cluster [sizing options](https://github.com/cvs/terraform-aws-EKSClusterResources?tab=readme-ov-file#input_size) | Implement security stack (items which can be done in the Terraform module). | | | |
| **Consulted** | | Provide consulting services to Product Teams to properly configure node-group sizing and guide on future run costs. | | Any deviations outside this standard which impact the configuration of the EKS cluster built by using the terraform modules.<br><br>Proper use of the building block by CSE. | | | | |
| **Informed** | Upon major updates to Terraform Building Blocks for EKSCluster and EKSClusterResources.<br><br>Upon release of new k8s releases and cvs AMI releases.<br><br>Upon release of an updated cvs security hardening standard by C&DT. | Upon major updates to Terraform Building Blocks for EKSCluster and EKSClusterResources.<br><br>Upon release of new k8s releases and cvs AMI releases. | | | | | | |

### Responsibility Model - Mode 2

A Mode 2 team (referenced as **Product Team** in the RACI) is responsible for EKS container infrastructure build, deployment, and operational activities hosted on AWS cvs Enterprise Cloud (TEC). They may, at their discretion, engage with the Infrastructure Service Delivery team to ensure alignment with TEC container standards.

#### RACI Matrix - Mode 2

| | **Product Team** | **UAMS** | **AIDE Architecture** | **AIDE Engineering** | **AIDE Cloud Operations** | **C&DT** | **Amazon** |
|---|---|---|---|---|---|---|---|
| **Responsible** | Deploy EKS cluster and internal resources with Terraform.<br><br>Deploy the containerized products, controllers, helm charts, k8s manifests to the cluster.<br><br>Creates GitHub repository for CI/CD, JFrog Artifactory Repository for container images.<br><br>Upgrades of k8s (control-plane, managed-nodes).<br><br>Patching of the EC2 managed nodes. | React to application and cluster health alerts by collaborating with Product Teams. (currently not offered) | | Release Golden AMI (updates, patches, etc).<br><br>Build and maintain Terraform Building Block for EKSCluster and EKSClusterResources. | Monitors AWS announcements, release notes for EKS, and notifies Product Teams.<br><br>Open case with AWS Support as needed during incidents. | Propose security hardening standard. | Releasing new EKS [platform versions](https://docs.aws.amazon.com/eks/latest/userguide/platform-versions.html) and applying them automatically for the control plane nodes. |
| **Accountable** | Define the metrics that lead to an efficient cluster control plane and application monitoring.<br><br>Implement security stack (items which can't be done in the Terraform module). | | Defining default cluster [sizing options](https://github.com/cvs/terraform-aws-EKSClusterResources?tab=readme-ov-file#input_size). | Implement security stack (items which can be done in the Terraform module). | | | |
| **Consulted** | | | Any deviations outside this standard which impact the configuration of the EKS cluster built by using the terraform modules. | | | | |
| **Informed** | Upon major updates to Terraform Building Blocks for EKSCluster and EKSClusterResources.<br><br>Upon release of new k8s releases and cvs AMI releases.<br><br>Upon release of an updated cvs security hardening standard by C&DT. | | | | | | |

### RACI Matrix for Mode 2 Teams by Activities

| **Lifecycle Theme** | **Activity** | **Description / Scope** | **Platform - Architecture Engineering** | **Platform - Solution Delivery** | **Platform - Operations** | **Product Team** |
|---|---|---|---|---|---|---|
| **Design / Build** | Infrastructure - Architecture | Technology standards, blueprint, guardrails | AR | I | I | I |
| | Infrastructure - Engineering | Infrastructure automation, building blocks | AR | I | C | I |
| | Infrastructure - Container Vulnerability Management | Hardening / scanning / patching golden AMIs | C | I | AR | CI |
| | Infrastructure - Compliance | Infrastructure platform standards SOP | AR | C | C | - |
| | Application - Deployment | Deployment of EKS Cluster with Node Groups | - | R | I | AR |
| | Application - Access Control | Setup / configuration - create and manage application RBAC Service Accounts; Create and manage OIDC Identity Providers / IRSA Pod Identity Associations | - | R | I | AR |
| | Application - CI/CD Pipeline | Deployment of Application Pipeline | - | - | - | AR |
| | Application - Cluster Monitoring Enablement | Cluster monitoring enablement and configuration | - | R | I | AR |
| | Application - Monitoring Enablement | Monitoring setup for health, performance, metrics | - | - | I | AR |
| | Application - Compliance | Application SOP / WP | - | - | - | AR |
| | Application - 3rd Party Tools Enablement | Management, Approvals, Setup, Guardrails for Worker/Pods only (control nodes excluded) | - | - | I | AR |
| **Run / Operate** | Infrastructure - Control Plane Maintenance | Maintenance (patching, upgrade) | I | C | AR | I |
| | Infrastructure - Control Plane Monitoring | Troubleshooting incoming incidents for control plane health | I | I | AR | I |
| | Infrastructure - Control Plane Troubleshooting | Verifying node status; Inspecting container runtime logs | I | I | AR | C |
| | Infrastructure - Control Plane Backup | N/A - cluster state and deployment managed via Infrastructure as Code, with deployed cluster in HA mode | N/A | N/A | N/A | N/A |
| | Infrastructure - Control Plane Vulnerability Management | Patching golden AMI; RBAC Audit and IAM Update | I | I | AR | I |
| | Application - Worker Plane Nodes / Node Groups / Pods Maintenance | Maintenance (patching, upgrade) | I | C | C | AR |
| | Application - Worker Plane / Pods Monitoring | Monitoring for Worker Plane / Pods health, performance, metrics | - | - | C | AR |
| | Application - CI/CD Pipeline Update and Monitoring | Maintenance and monitoring for application CI/CD pipeline | I | I | I | AR |
| | Application - Worker Plane/ Pods / Image Vulnerability Management | Container Image Scanning; Dependency Scanning | I | I | I | AR |
| | Application - Worker Plane / Pods Troubleshooting | Check pod status, events, and logs; Validate config maps, secrets, and environment variables | - | - | C | AR |
| | Application - Custom resources management | Creation and management Container Kubernetes resources like namespaces, secrets, quotas, limits, etc. | - | I | I | AR |
| | Application - External integration and connectivity | External connectivity to resources (i.e. AWS accounts, 3rd party services, etc.) | - | I | I | AR |
| | Application - Cost Reporting and Optimization | Cluster cost reporting and optimization configuration changes | - | - | - | AR |
| | Application - Testing, SDLC, Change Process | App testing Guidelines for application updates; ITSM Change process (guidance DEV -> TST -> PRD) | - | - | I | AR |
| | Application - Resources Backup | Backup of app resources, config files, etc. | - | C | C | AR |
| | Application - Access Control | Group membership of application admins (Okta Group MyAccess) | - | - | - | AR |

**Legend:**
- **R** - Responsible: The party who performs the activity
- **A** - Accountable: The party ultimately answerable for the activity
- **C** - Consulted: Those whose input is sought
- **I** - Informed: Those who are kept updated on progress

---

## Build / Configuration Guidance

The following section represents **non-negotiable** build configuration(s) for provisioning of the service.

### Conventions

- **Naming Standards**: Please follow the [AIDE naming standards](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions#4.67-AWS-AppStream-2.0) when creating Amazon Elastic Kubernetes Service (EKS) components.
- **Tagging Standards**: Please apply the [AIDE tagging standards](https://example.com/sites/DevOpsCloudEnablement/SitePages/Tagging-Standard.aspx) when creating Amazon Elastic Kubernetes Service (EKS) components.

### Network

- **Network Access**: Kubernetes services will be exposed to the cvs network via an ALB ingress-controller which will use the web subnets. To expose a service externally, outside the cvs network, an internet-facing NLB will be created in _tec-sec-sec-prd_ which will have the ALB registered in the Palo Alto firewalls.

- **Regions / AZ**: EKS clusters can only be created within the regions supported by TEC. Worker Nodes will be attached to the app subnets and we are also introducing new subnets for intra-cluster pod connectivity. The design includes the addition of the **100.64.64.0/18** CIDR range to the existing functional VPCs. The EKS subnets will have their Name tag as: _${VPCNameTag}-eks-az1, ${VPCNameTag}-eks-az2, ${VPCNameTag}-eks-az3_.

- **DNS Reference**: Upon creation of an ingress, via the ALB ingress controller, the external-dns controller has the ability to create Route53 CNAME records in _tec-cpe-shs-prd_ inside the N1 hosted zones (com, ent, man, pdt, rnd), which reference the Amazon AWS DNS assigned to the ALB. Only [one annotation](https://kubernetes-sigs.github.io/aws-load-balancer-controller/v2.4/guide/integrations/external_dns/) is required for this to work; see our example [here](https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/demo-app/manifest/2048-demo-ingress.yml).

- **Endpoint Consumption**: The EKS cluster will be accessed by using the EKS cluster endpoint provided by AWS.

### Security

- **Access to the service / Authentication / Authorization**: The EKS API server endpoint access has to be configured as private - this will allow connectivity only from cvs network. The cluster can be accessed via _kubectl_ (consumer will need to use _aws configure sso_ command) and via the AWS Management Console.

- **Encryption**: The TEC-EKS customer managed key will be used to encrypt the secrets stored inside the etcd.

- **Security Group (Security)**: The default security groups are created via the cvs-EKS terraform module.

- **AMI**: Cloud Engineering releases EKS AMIs for each supported k8s version.

- **Hardening**: [CIS Amazon Elastic Kubernetes Service (EKS) Benchmark](https://cvs-quality.veevavault.com/ui/#permalink=V19000000010086) will be followed, with several items implemented in the AMI/TF BB, while others need to be taken into consideration by the product teams.

### Operations

- **Monitoring**: EKS clusters will be onboarded automatically into Splunk and Wiz and on-demand into AppDynamics.
  - **Tier 1**: Free; Metrics and pod logs are available in Splunk;
  - **Tier 2**: Paid; Includes Tier 1, plus onboard into AppDynamics;

- **Backup**: N/A

- **Maintenance/Patching**: Amazon AWS is responsible to patch the control plane nodes. As new Kubernetes minor versions are released and Amazon AWS begins to support them, the clusters can be upgraded (both control-plane nodes and managed-node groups, subject to availability as we rely on Golden AMI releases).

There is currently no platform alerting offering in place. Product Teams (Mode 1 and Mode 2) are required to set up their own system. This can be done in Splunk, or the team can set up their own tools (Prometheus/Grafana, CloudWatch Container Insights, etc.).

Each month, Golden AMIs will be released, which will include patches for each of the supported Kubernetes minor versions at cvs (i.e., 1.28, 1.29, etc.).

As a result, each Mode 2 team will be responsible for running a new plan and apply in Terraform Enterprise and getting their nodes replaced with new ones running the latest minor version of the Golden AMI.

For Mode 1 teams, patching will be done in the same fashion, but by Cloud Operations.

### Resiliency

- Amazon EKS runs and scales the Kubernetes control plane across multiple AWS Availability Zones to ensure high availability.
- The worker nodes will be distributed in TEC AZs (app and eks subnets) and the ALBs likewise (web subnets).

---

## Design / Well-Architected Guidance

The following section represents recommendations (should do) for designing and running the service.

### Security

- Public API server endpoint access is not allowed.
- KMS key will be used to encrypt the secrets in etcd.
- IRSA will be used for Kubernetes controllers (ALB, cluster-autoscaler, external-dns, vpc-cni).
- Cluster Access Entries are created which map between AWS Permission Sets / IAM Roles and k8s Groups inside the EKS cluster.

### Reliability

- The Kubernetes controllers (ALB, cluster-autoscaler, external-dns) should run on on-demand nodes.
- At least two on-demand nodes should be created and the others can be spot nodes.

### Performance

- Pods will communicate with each other via the EKS subnets only.
- As the number of replicas for a deployment increases the cluster-autoscaler will kick in and increase the desired size of the autoscaling-group.
- Monitoring the cluster performance can be done in Splunk.

### Cost Optimization

- **Spot instances are highly recommended**. Spot Instances are a great fit to run fault-tolerant applications on our Kubernetes clusters such as batch processing, Big Data ETLs using Apache Spark, and stateless API endpoints, because the scheduler provides built-in mechanisms to manage interruptions gracefully.

- Ideally we'd want two on-demand instances and the rest can be Spot instances. The cluster-autoscaler will ensure the EKS cluster has the required number of nodes (scale up/down).

- Our main cost will come from the on-demand EC2 instances used. Upon cluster creation, the computed min, max and desired values (size of the ASG), will dictate how many EC2s will run in a node-group. The instance type will dictate [how many pods can run](https://github.com/awslabs/amazon-eks-ami/blob/main/templates/shared/runtime/eni-max-pods.txt) on a worker node, and thus the number of pods should be used when deciding to size a cluster.

- With the launch of [extended-support](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html#extended-support-faqs) for Kubernetes versions, an additional cost will be incurred for the control-plane when the version transitions from standard-support to extended-support.

### Operational Excellence

- Product Teams will use IaC to deploy their cluster by referencing the [EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster) and [EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) terraform modules.
- DEV - TST - PRD environments will be used in this order.
- Product Teams will use JFrog Artifactory to store their Container Images.
- Product Teams can use GitHub Actions to deploy their applications and tools into the EKS Cluster.

---

## Link to Sample Terraform Templates

The following section provides a link to Terraform templates which include the **Build Configuration** section requirements:

- [terraform-aws-EKSCluster](https://github.com/cvs/terraform-aws-EKSCluster) - Control plane provisioning module
- [terraform-aws-EKSClusterResources](https://github.com/cvs/terraform-aws-EKSClusterResources) - Data plane and operational components module

### EKSClusterResources Subordinate Modules

The EKSClusterResources Building Block incorporates the following subordinate modules and controllers:

- [AWS Load Balancer Controller](https://github.com/kubernetes-sigs/aws-load-balancer-controller) - ALB/NLB ingress management
- [Kubernetes Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/charts/cluster-autoscaler#aws---using-auto-discovery-of-tagged-instance-groups) - Automatic node scaling
- [Amazon Elastic Block Store (EBS) CSI driver](https://github.com/kubernetes-sigs/aws-ebs-csi-driver) - EBS volume provisioning
- [ExternalDNS](https://github.com/kubernetes-sigs/external-dns/blob/master/docs/tutorials/aws.md#using-helm-with-oidc) - Automatic Route53 DNS management
- [AppDynamics ClusterAgent](https://github.com/CiscoDevNet/appdynamics-charts/tree/master/cluster-agent) (optional) - Application Performance Monitoring
- [Kubernetes Metrics Server](https://github.com/kubernetes-sigs/metrics-server/tree/master/charts/metrics-server) (optional) - Resource metrics collection
- [Splunk OpenTelemetry Collector for Kubernetes](https://github.com/signalfx/splunk-otel-collector-chart) - Log and metrics aggregation
- [Wiz Connect for Kubernetes](https://docs.wiz.io/wiz-docs/docs/auto-connect-clusters) - Security scanning and compliance
- [Kubernetes Secrets Store CSI Driver](https://github.com/kubernetes-sigs/secrets-store-csi-driver) - Secrets management interface
- [AWS Secrets Manager and Config Provider for Secret Store CSI Driver](https://github.com/aws/secrets-store-csi-driver-provider-aws) - AWS Secrets Manager integration
- [amazon-vpc-cni-k8s](https://github.com/aws/amazon-vpc-cni-k8s) - VPC networking for pods

---

## Related Documentation

- [ADR-000: Alignment with cvs EKS Standard](../ADRs/ADR-000-alignment-with-cvs-eks-standard.md)
- [AIDE AWS Services Naming Conventions](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions)
- [New TFC Project IaC Pipeline](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5816975566/New+TFC+Project+IaC+Pipeline)
- [CIS Amazon EKS Benchmark](https://cvs-quality.veevavault.com/ui/#permalink=V19000000010086)
