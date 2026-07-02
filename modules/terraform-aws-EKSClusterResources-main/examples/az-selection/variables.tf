// Define the variables for your deployment here

variable "primary_region" {
  type        = string
  description = "The primary AWS region where all AWS resources will be deployed."
  validation {
    condition = contains([
      "us-east-1",
      "us-west-2",
      "ap-northeast-1",
      "ap-southeast-1",
      "ap-southeast-3",
      "eu-central-1",
      "eu-west-1"
    ], var.primary_region)
    error_message = "primary_region must be one of the valid TEC AWS regions: us-east-1, us-west-2, ap-northeast-1, ap-southeast-1, ap-southeast-3, eu-central-1, or eu-west-1"
  }
  default = "us-east-1"
}

# Splunk Tokens will be configured via Variable Sets in the TFC Workspace

variable "splunk_hec_token_k8s_events" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_objects" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "splunk_hec_token_k8s_metrics" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_client_id" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_secret" {
  type      = string
  sensitive = true
  nullable  = false
}

variable "wiz_broker_client_id" {
  type     = string
  nullable = false
}

variable "wiz_broker_secret" {
  type      = string
  sensitive = true
  nullable  = false
}
variable "tf_cluster_workspace" {
  type        = string
  description = "The name of the Terraform Workspace which built the EKS Cluster."
}

variable "tf_cluster_organization" {
  type        = string
  description = "The name of the Terraform Organization which contains the EKS Cluster workspace."
}

variable "tf_cluster_id" {
  type        = string
  description = "The ID of the cluster in the EKSCluster workspace outputs map."
  default     = "cluster1"
}

# SecTools integrations will be configured via Variable Sets in the TFE Workspace
# Required for Azure Arc registration and Microsoft Defender deployment

variable "app_secret" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Application secret for Azure Arc and Defender deployment"
}

variable "azure_client_id" {
  type        = string
  sensitive   = false
  description = "Azure service principal application ID for Arc and Defender deployment"
}

variable "azure_service_principal_certificate" {
  type        = string
  sensitive   = true
  description = "Azure service principal certificate (base64-encoded)"
}

variable "azure_tenant_id" {
  type        = string
  sensitive   = false
  description = "Azure tenant ID (cvs Entra ID)"
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = false
  description = "Azure subscription ID for Arc deployment"
}
