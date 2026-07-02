data "aap_inventory" "production_inventory" {
  name              = "TF-POC"
  organization_name = "Enterprise Cloud Services"
}

data "aap_job_template" "production_template" {
  name              = "eks-single-run"
  organization_name = "Enterprise Cloud Services"
}

resource "aap_host" "eks" {
  inventory_id = data.aap_inventory.production_inventory.id
  name         = data.aws_eks_cluster.EKSCluster.id
  description  = "EKS cluster managed by Terraform - Azure Arc and Defender deployment target"

  # Only non-sensitive metadata in host variables (visible in AAP inventory)
  variables = jsonencode({
    cluster_name      = data.aws_eks_cluster.EKSCluster.id
    cluster_arn       = data.aws_eks_cluster.EKSCluster.arn
    region            = local.cluster_values.region
    update_kubeconfig = local.cluster_values.update-kubeconfig

    # Azure non-sensitive config
    azure_tenant_id       = var.azure_tenant_id
    azure_subscription_id = var.azure_subscription_id
    azure_resource_group  = var.azure_arc_resource_group
    azure_location        = var.azure_arc_location
    azure_law_workspace   = var.azure_arc_law_workspace

    shared_tags = var.shared_tags
  })
}
resource "aap_job" "run_arc" {
  job_template_id = data.aap_job_template.production_template.id
  inventory_id    = data.aap_inventory.production_inventory.id

  /*
    Pass sensitive credentials via extra_vars (job-scoped, not stored in inventory)
    and target_host to limit job execution to specific host
    
    IMPORTANT: The job template "eks-single-run" must have "Variables" enabled 
    in "Prompt on Launch" settings. Otherwise AAP will ignore these variables.
    
    SECURITY: Sensitive credentials are passed here instead of host.variables
    to avoid storing secrets permanently in AAP inventory.
   */

  extra_vars = jsonencode({
    target_host = aap_host.eks.name

    # AWS temporary credentials from Vault (sensitive)
    aws_access_key_id     = var.vault_aws_access_credentials.access_key
    aws_secret_access_key = var.vault_aws_access_credentials.secret_key
    aws_session_token     = var.vault_aws_access_credentials.security_token
    # Azure credentials (sensitive)
    azure_client_id                     = var.azure_client_id
    azure_service_principal_certificate = base64decode(var.azure_service_principal_certificate)
  })

  /*
    wait_for_completion - Terraform will wait until this aap_job resource is created, 
    reaches any final status and then, proceeds with the following resource operation
  */
  wait_for_completion                 = true
  wait_for_completion_timeout_seconds = 1800 # 30 minutes

  depends_on = [
    aap_host.eks,
    module.node-group
  ]
}
