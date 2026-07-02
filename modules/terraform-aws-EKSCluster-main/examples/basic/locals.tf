// Define locals (non-input variables) here

locals {
  // ============================================================================
  // SHARED TAGS: Mandatory AWS tags for all resources
  // ============================================================================
  //
  // The following tags are REQUIRED on all AWS resources and are automatically
  // applied by the SharedTags/validator module. These tags ensure compliance
  // with cvs cloud standards and enable:
  //  • Cost tracking and chargeback
  //  • Resource ownership and accountability
  //  • Automated operations and policies
  //  • Compliance and audit trails
  //
  // Tags applied automatically by validator module:
  //  • version: Tagging standard version (always "2022-03-30")
  //  • apms-id: APMS application identifier (from workspace)
  //  • application-name: Human-readable application name
  //  • application-owner: Owner's email address
  //  • environment-id: Environment (dev, tst, prod)
  //  • it-technical-owner: Technical owner's email address
  //
  // IMPORTANT: The SharedTags module handles tag validation and application
  // automatically. You do NOT need to manually specify these tags on every
  // resource. Instead, use: shared_tags = local.shared_tags
  //
  // Example of where to use shared_tags:
  //   tags = merge(local.shared_tags, {
  //     Name = "my-resource"
  //     custom-tag = "value"
  //   })
  //
  // See docs/reference/aws-tagging-standard.md for complete tagging documentation
  // NOTE: shared_tags is defined in shared-tags.tf (READ-ONLY template)
  // Do not redefine it here - it is managed by the SharedTags validator module

  // ============================================================================
  // VAULT AWS SECRET ROLE: For authenticating with AWS via Vault
  // ============================================================================
  //
  // The name of the AWS secret backend role to read credentials from the AWS
  // secrets engine for the hashicorp/aws provider.
  //
  // This role is used by the Vault AWS secrets engine to generate temporary
  // AWS credentials (access key, secret key, and security token) via STS.
  // The role name should not include leading or trailing slashes.
  //
  // NOTE: This is different from TFC_VAULT_RUN_ROLE, which is used for
  // authenticating the Terraform Cloud workspace with HCP Vault. This role
  // is specifically for obtaining AWS credentials from Vault's AWS secrets
  // engine backend.
  //
  // The value is derived from the SharedTags validator module, which constructs
  // the role name based on workspace configuration and tagging standards.
  vault_aws_secret_role = local.validator.vault_aws_secret_role

  // ============================================================================
  // VALIDATOR MODULE OUTPUT: Contains validated tags and configuration
  // ============================================================================
  //
  // The validator module (SharedTags) validates your workspace configuration
  // against cvs standards and produces:
  //  • shared_tags: Validated mandatory tags (see above)
  //  • vault_aws_secret_role: Role name for AWS credential retrieval
  //  • Other validated configuration values
  //
  // All outputs of the validator module are available as local.validator.*
  // Reference them as needed in your Terraform code
}
