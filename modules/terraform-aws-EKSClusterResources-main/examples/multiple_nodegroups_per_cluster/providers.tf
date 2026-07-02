// ============================================================================
// Vault Provider Configuration
// ============================================================================
//
// The Vault provider configuration is intentionally empty as authentication
// is derived from Terraform Cloud workspace environment variables.
//
// Required Environment Variables (set in TFC workspace):
//   - TFC_VAULT_RUN_ROLE: Vault role name for workspace authentication
//     Format: <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth
//     Example: 12345-GMS-dev-auth
//
//   - hcp-vault-prd-metadata: Variable set (automatically added for projects,
//     but must be manually added for additional workspaces created outside projects)
//
// ============================================================================

provider "vault" {
  // Configuration is auto-derived from TFC workspace environment variables
}

// ============================================================================
// Primary AWS Provider (Production Account)
// ============================================================================
//
// This is the default AWS provider for resources in your production account.
// Credentials are obtained from HCP Vault using the workspace-specific role
// derived from your shared_tags configuration.
//
// The vault_aws_secret_role is automatically constructed from your workspace
// configuration (see locals.tf for details).
//
// ============================================================================

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See locals.tf - auto-constructed from workspace config
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ============================================================================
// Multi-Region Provider Aliases (Optional)
// ============================================================================
//
// Uncomment and configure these providers for cross-region deployments where
// you need to deploy resources in regions other than your primary region.
//
// Use case examples:
//   - Deploying resources in multiple regions for high availability
//   - Regional-specific resources (e.g., regional S3 buckets)
//   - Cross-region replication configurations
//
// Usage in resources:
//   - Reference via provider = aws.eu-central-1
//   - Or pass via providers = { aws = aws.eu-central-1 } in module calls
//
// Documentation:
//   https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations
//
// ============================================================================

// provider "aws" {
//   alias      = "eu-central-1"
//   region     = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ============================================================================
// HCP Packer Provider (for Golden AMI lookups)
// ============================================================================
// Uncomment to authenticate to HCP Packer for EC2 Golden AMI data sources.
// Requires var.hcp_client_id and var.hcp_client_secret (set in TFC workspace).
//
// provider "hcp" {
//   client_id     = var.hcp_client_id
//   client_secret = var.hcp_client_secret
// }

// ============================================================================
// Disaster Recovery (DR) / Cross-Region Replication Provider (Optional)
// ============================================================================
//
// REQUIRED for: RDS and RDS Aurora cross-region replication configurations
//
// This provider is automatically configured to use the DR region paired with
// your primary region according to cvs's DR strategy:
//   - us-east-1 (USVGA) → us-west-2 (USORE)
//   - eu-central-1 (DEFRA) → eu-west-1 (IEDUB)
//   - ap-northeast-1 (JPTYO) → ap-southeast-1 (SGSIN)
//
// Usage in RDS modules:
//   - Pass via providers = { aws.dr = aws.dr } in RDS module calls
//   - See iac/examples/rds-instance.tf for example usage
//
// NOTE: You must uncomment the aws.dr provider configuration in providers.tf
//       before using it in RDS resources.
//
// ============================================================================

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"      // USVGA → USORE
//     eu-central-1   = "eu-west-1"       // DEFRA → IEDUB
//     ap-northeast-1 = "ap-southeast-1"  // JPTYO → SGSIN
//   }
// }
//
// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }
