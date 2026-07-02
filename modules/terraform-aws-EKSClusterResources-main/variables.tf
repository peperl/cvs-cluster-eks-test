locals {
  desired_size_map = {
    xsmall = 1
    small  = 2
    medium = 4
    large  = 6
    xlarge = 10
  }

  min_size_map = {
    xsmall = 1
    small  = 1
    medium = 2
    large  = 3
    xlarge = 5
  }

  max_size_map = {
    xsmall = 2
    small  = 4
    medium = 8
    large  = 12
    xlarge = 20
  }

  node_groups_config = var.size_override == false ? map({
    ami_id                             = var.ami_id
    ami_type                           = var.ami_id == "" ? var.ami_type : "CUSTOM"
    k8s_version_override               = var.k8s_version_override
    capacity_type                      = "ON_DEMAND"
    desired_size                       = local.desired_size_map_value
    instance_types                     = var.instance_types
    labels                             = null
    taints                             = {}
    maximum_size                       = local.max_size_map_value
    minimum_size                       = local.min_size_map_value
    disk_size                          = 20
    single_az_node_group               = false
    additional_node_security_group_ids = []
  }) : var.node_groups_config

  # On-Demand Node Group(s) configuration. We build a single Node Group based on T-Shirt size when size_override is false
  #count_node_groups      = length(local.node_groups_config)
  desired_size_map_value = local.desired_size_map[var.size]
  min_size_map_value     = local.min_size_map[var.size]
  max_size_map_value     = local.max_size_map[var.size]

  metrics_server_count            = var.enable_metrics_server == true || var.appdynamics_token != null ? 1 : 0
  appdynamics-cluster-agent_count = var.appdynamics_token != null ? 1 : 0
  eks_shared_tags                 = var.cluster_shared_tags
  k8s_version_override            = var.k8s_version_override == null ? data.aws_eks_cluster.EKSCluster.version : var.k8s_version_override
}

variable "cluster_name" {
  type        = string
  description = "The EKS cluster name deployed by the control plane module."
}

variable "cluster_region" {
  type        = string
  description = "The AWS region where the EKS cluster is deployed."
}

variable "cluster_vpc_id" {
  type        = string
  description = "The VPC ID associated with the EKS cluster."
}

variable "cluster_node_security_group_id" {
  type        = string
  description = "The node security group ID managed by the EKS control plane module."
}

variable "cluster_oidc_provider_arn" {
  type        = string
  description = "The ARN of the EKS cluster OIDC provider."
}

variable "cluster_shared_tags" {
  type        = map(string)
  default     = {}
  description = "Shared tags exported from the EKS control plane module used by resources in the cluster workspace."
}

variable "ebs_key_arn" {
  type        = string
  default     = ""
  description = "Optional ARN of the KMS key used for EBS encryption on the managed node groups."
}

variable "eks_primary_subnet_ids" {
  type        = list(string)
  description = "The subnet IDs used for the EKS cluster node groups. Provide explicit subnet IDs rather than relying on account-specific naming conventions."
}

variable "k8s_version_override" {
  type        = string
  default     = null
  description = <<-EOT
    (Optional — use discouraged.) Overrides the Kubernetes version used when
    selecting node AMIs and internal components, independently of the control
    plane version discovered from the EKSCluster workspace.

    Use only during a rolling cluster upgrade when the control plane has already
    been upgraded but nodes are still on the previous version. The value must be
    at most one minor version behind the control plane (N-1 skew policy).
    See: https://kubernetes.io/releases/version-skew-policy/

    Leave null (the default) in all other cases — the module derives the correct
    version from the control plane automatically.
  EOT
}

variable "namespaces" {
  type        = list(string)
  description = <<-DESC
    Kubernetes namespaces to create for application workloads.

    The `default` namespace must NOT be used — this is mandated by the CIS
    Kubernetes Benchmark and the cvs EKS Hardening Standard. System
    namespaces (kube-system, kube-public) are read-only for application teams.

    Each namespace receives full RBAC access for the application team and is
    wired for Splunk log forwarding automatically.
    https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/
  DESC
}

variable "hosted_zone_id" {
  type        = string
  default     = ""
  description = <<-DESC
    The Route 53 hosted zone ID in which external-dns will create DNS A records.
    Leave empty to disable external-dns.
  DESC
}

variable "external_dns_cross_account_iam_role" {
  type        = string
  default     = ""
  description = "Optional IAM role ARN that external-dns should assume when managing DNS records across accounts. Leave empty if not required."
}

variable "instance_types" {
  type        = list(string)
  default     = ["m5.large", "m5.xlarge"]
  description = "List of instance types associated with the EKS On-Demand Node Group"
}

variable "size" {
  type        = string
  default     = "small"
  description = <<-DESC
    T-shirt size for the default node group. Ignored when `size_override = true`.

    | Size   | Desired | Min | Max |
    |--------|---------|-----|-----|
    | xsmall | 1       | 1   | 2   |
    | small  | 2       | 1   | 4   |
    | medium | 4       | 2   | 8   |
    | large  | 6       | 3   | 12  |
    | xlarge | 10      | 5   | 20  |

    For custom node group configurations use `size_override = true` and
    define `node_groups_config` explicitly.
  DESC
  validation {
    condition     = contains(["xsmall", "small", "medium", "large", "xlarge"], var.size)
    error_message = "Not a valid size for the EKS cluster!"
  }
}

variable "size_override" {
  type        = bool
  default     = false
  description = "Whether to ignore the `size` variable and define custom values for ASG min/desired/max and number of Node Groups"
}

variable "node_groups_config" {
  type = map(object({
    ami_id                             = optional(string)
    ami_type                           = optional(string)
    k8s_version_override               = optional(string)
    capacity_type                      = string
    desired_size                       = number
    disk_size                          = number
    instance_types                     = list(string)
    labels                             = optional(map(string))
    taints                             = optional(any, {})
    maximum_size                       = number
    minimum_size                       = number
    single_az_node_group               = optional(bool, false)
    additional_node_security_group_ids = optional(list(string), [])
    node_group_name_override           = optional(string)
    availability_zone                  = optional(string)
  }))
  default     = {}
  description = "Node Groups(s) configuration. Min, Max and Desired size for the ASG, plus instance types, disk size, Node Group type (SPOT/ON_DEMAND) and if all nodes need to run in a single AZ. Please consider the security implications of using the *additional_node_security_group_ids* parameter, as the managed security group of the managed nodes should be sufficient"
}

variable "splunk_hec_token_k8s_events" {
  type        = string
  nullable    = false
  description = "The Splunk destination HTTP collector token for kubernetes events. This variable will be configured via the Splunk variable set in the workspace"
}

variable "splunk_hec_token_k8s_objects" {
  type        = string
  nullable    = false
  description = "The Splunk destination HTTP collector token for kubernetes objects. This variable will be configured via the Splunk variable set in the workspace"
}

variable "splunk_hec_token_k8s_metrics" {
  type        = string
  nullable    = false
  description = "The Splunk destination HTTP collector token for kubernetes metrics. This variable will be configured via the Splunk variable set in the workspace"
}

variable "splunk_hec_destination" {
  type        = string
  default     = "lusnamsplunkp002.cvs.com"
  description = "The Splunk destination HTTP collector URL"
}

variable "enable_metrics_server" {
  type        = bool
  default     = false
  description = "Whether to install the [Metrics Server](https://docs.aws.amazon.com/eks/latest/userguide/metrics-server.html) chart. Upon enablement of AppDynamics this will be also installed"
}

variable "ami_id" {
  type        = string
  default     = ""
  description = "AMI to use for nodes, if not using the default latest Bottlerocket."
}

variable "appdynamics_token" {
  type        = string
  default     = null
  description = "Token to identify the cluster within the AppDynamics solution"
}

variable "ami_type" {
  type        = string
  default     = "BOTTLEROCKET_x86_64"
  description = "The AMI type to use for the EKS nodes. Defaults to BOTTLEROCKET_x86_64."
}

variable "wiz_client_id" {
  type        = string
  nullable    = false
  description = "Client ID of the Wiz service account(GraphQL API). This variable will be configured via the Wiz variable set in the workspace"
}

variable "wiz_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Client token of the Wiz service account (GraphQL API). This variable will be configured via the Wiz variable set in the workspace"
}

variable "wiz_broker_client_id" {
  type        = string
  nullable    = false
  description = "Client ID of the Wiz service account (Kubernetes Connector). This variable will be configured via the Wiz variable set in the workspace"
}

variable "wiz_broker_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Client token of the Wiz service account(Kubernetes Connector). This variable will be configured via the Wiz variable set in the workspace"
}

variable "enable_secrets_store_aws_provider" {
  type        = bool
  default     = false
  description = "Whether to enable Secrets Store CSI Driver and the AWS provider. You also need to configure [namespace_for_secrets_manager](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_namespace_for_secrets_manager), [secrets_manager_arn](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_secrets_manager_arn), [kms_key_arn_for_secrets_manager](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_kms_key_arn_for_secrets_manager) for this work"
}

variable "namespace_for_secrets_manager" {
  type        = string
  default     = "kube-system"
  description = "The k8s namespace (one of [namespaces](https://github.com/cvs/terraform-aws-EKSClusterResources/tree/main#input_namespaces) used for the business application) in which the AWS provide for Secrets Store CSI Driver will be used"
}

variable "secrets_manager_arn" {
  type        = string
  default     = null
  description = "The ARN of the Secrets Manager used in this project"
}

variable "kms_key_arn_for_secrets_manager" {
  type        = string
  default     = null
  description = "The ARN of the KMS Key used in conjunction with Secrets Manager"
}

variable "enable_s3_csi_driver" {
  type        = bool
  default     = false
  description = <<-DESC
    Whether to enable mountpoint S3 CSI Driver installation.
    S3 buckets have to be created outside of this building block.
    More information can be found in [examples](/examples/s3-csi-driver).
  DESC
}

variable "enable_efs_csi_driver" {
  type        = bool
  default     = false
  description = <<-DESC
    Whether to enable EFS CSI Driver installation.
    EFS volumes have to be created outside of this building block.
    More information can be found in [examples](/examples/efs-csi-driver).
  DESC
}

variable "app_repositories" {
  type        = any
  default     = []
  description = <<-DESC
    GitHub repository name(s) (within the cvs organisation) that deploy
    to this cluster via GitHub Actions OIDC authentication.

    For each repository listed, an IAM role (`<CLUSTER_NAME>-GitHub-CD`) with a
    trust policy scoped to that repo's OIDC identity is created, enabling keyless
    AWS authentication from GitHub Actions workflows without storing credentials.

    This covers EKS kubectl access only. If the workflow also needs custom AWS
    permissions (S3, ECR, cross-account, etc.), provision an additional role using
    terraform-aws-GitHubActionsIntegrationPattern alongside this module:
    https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern

    As the cluster API endpoint is private, workflows must run on a
    self-hosted runner with network access to the cluster.
    See: docs/how-to/cicd-github-actions.md
  DESC
}

variable "resource_adoption" {
  type        = bool
  default     = true
  description = <<-DESC
    (Internal Use Only) Controls whether Terraform adopts pre-existing
    Kubernetes resources (namespaces, service accounts, RBAC) rather than
    failing when they already exist.

    Set to `false` only when migrating a cluster that was originally built with
    EKSClusterResources v2.0.0 or earlier. Once migrated, leave as `false` —
    do not flip back to `true` unless rebuilding the cluster from scratch.

    See also: https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-vpc-cni-resource-adoption-error.md
  DESC
}

variable "enable_cluster_autoscaler" {
  type        = bool
  default     = true
  description = "Flag to disable the cluster autoscaler module"
}

variable "enable_prefix_delegation" {
  type        = bool
  default     = false
  description = <<-EOT
    Enable prefix delegation for improved pod density and IP efficiency on the AWS VPC CNI.
    
    When enabled, the CNI plugin assigns /28 IP prefixes to instances instead of individual IPs.
    This allows significantly more pods per node and better network efficiency.
    
    REQUIREMENTS:
    - Cluster must use EC2 instance types with AWS Nitro system (most modern instances).
      Nitro instances include: t3/t3a, t4g, m5/m5a/m5n/m6i/m6a/m7i, c5/c5a/c6i, r5/r5a/r6i, 
      and newer generation types.
      See: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-types.html#ec2-nitro-instances
    
    BEST PRACTICES:
    - When enabled: use warm_prefix_target to keep prefixes ready (defaults to 1).
    - Monitor IP utilization before enabling to ensure your node groups use Nitro instances.
  EOT
}

variable "warm_prefix_target" {
  type        = number
  default     = null
  description = <<-EOT
    Number of /28 IP prefixes to keep ready in advance when prefix delegation is enabled.
    
    Only applicable when enable_prefix_delegation = true.
    If not specified, defaults to 1 when prefix delegation is enabled.
    If specified, overrides the default.
    
    Increasing this value improves cold-start pod provisioning but uses more IPs.
    Typical values: 1-3. Higher values provide faster pod launches but consume more IPs.
  EOT
}

variable "attach_cloudwatchagent_managedpolicy" {
  type        = bool
  default     = false
  description = <<-DESC
    This should be set to `true` if there is a requirement to attach `CloudWatchAgentServerPolicy` managed IAM policy in the worker node IAM role.
  DESC
}

variable "splunk_otel_resources" {
  type = object({
    limits = object({
      cpu    = string
      memory = string
    })
  })
  default = {
    limits = {
      cpu    = "200m"
      memory = "500Mi"
    }
  }
  description = "Resource limits for the Splunk OTel agent"
}

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "vault_aws_access_credentials" {
  description = "Vault AWS access credentials for use by Ansible in AAP for AWS CLI operations"
  type = object({
    access_key     = string
    secret_key     = string
    security_token = string
  })
  sensitive = true
}

variable "azure_client_id" {
  description = "Azure service principal application ID for Arc and Defender deployment. Set via Terraform Variable Set."
  type        = string
  sensitive   = false
}

variable "azure_service_principal_certificate" {
  description = "Azure service principal certificate encoded as a single-line base64 string."
  type        = string
  sensitive   = true
}

variable "azure_tenant_id" {
  description = "Azure tenant ID (cvs Entra ID)"
  type        = string
  sensitive   = false
}

variable "azure_subscription_id" {
  description = "Azure subscription ID for Arc deployment"
  type        = string
  sensitive   = false
}

variable "azure_arc_resource_group" {
  description = "Azure resource group for Arc-enabled EKS clusters"
  type        = string
  default     = "aztec-rg-ent-arc-eks-prd-neu-001"
}

variable "azure_arc_location" {
  description = "Azure region for Arc deployment"
  type        = string
  default     = "northeurope"
}

variable "azure_arc_law_workspace" {
  description = "Azure Log Analytics Workspace resource ID for Microsoft Defender"
  type        = string
  default     = "/subscriptions/aed06601-7b18-401c-bb4a-4628cf583c6e/resourcegroups/aztec-rg-ent-sec-prd-neu-001/providers/microsoft.operationalinsights/workspaces/aztec-log-ent-sec-prd-neu-001"
}
