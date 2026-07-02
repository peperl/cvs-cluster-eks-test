provider "vault" {
  // This configuration is intentionally empty as it is now derived from the
  // workspace environment variables. The following are expected to be set.

  // TFC_VAULT_RUN_ROLE
  //  - The name of the Vault role to authenticate this workspace with HCP Vault
  //  - This value is of the form <APMS_ID>-<Org 3 Chars in all CAPS>-<env 3 chars>-auth

  // hcp-vault-prd-metadata
  //  - variable set must be set to the workspace, this is automatically done for projects
  //    but not for any additional workspace created manually
}

data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = local.vault_aws_secret_role // See shared-tags.tf
  type    = "sts"
}

provider "aws" {
  region     = var.primary_region
  access_key = data.vault_aws_access_credentials.creds.access_key
  secret_key = data.vault_aws_access_credentials.creds.secret_key
  token      = data.vault_aws_access_credentials.creds.security_token
}

// ---- hashicorp/aws provider aliases for multi-region deployments ----

// Uncomment/update for cross-region deployments where you selectively need to deploy some resources
// in the non-default region. See
// https://developer.hashicorp.com/terraform/language/providers/configuration#referring-to-alternate-provider-configurations

// provider "aws" {
//   region     = "eu-central-1"
//   alias      = "eu-central-1"
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }

// ---- DR/Cross-Region replication provider config for AWS RDS, RDSAurora instances ----

// locals {
//   dr_region = local.dr_region_map[var.primary_region]
//   dr_region_map = {
//     us-east-1      = "us-west-2"
//     eu-central-1   = "eu-west-1"
//     ap-northeast-1 = "ap-southeast-1"
//   }
// }

// provider "aws" {
//   alias      = "dr"
//   region     = local.dr_region
//   access_key = data.vault_aws_access_credentials.creds.access_key
//   secret_key = data.vault_aws_access_credentials.creds.secret_key
//   token      = data.vault_aws_access_credentials.creds.security_token
// }
