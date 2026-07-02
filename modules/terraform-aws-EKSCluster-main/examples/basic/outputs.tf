// ============================================================================
// EKS CLUSTER OUTPUTS
// ============================================================================
//
// These outputs are defined in main.tf alongside the eks_cluster module.
// They are REQUIRED for the EKSClusterResources module to consume via the
// tfe_outputs data source.
//
// DO NOT REMOVE OR RENAME the outputs in main.tf:
//   - cluster_name
//   - cluster_endpoint
//   - cluster_ca_cert
//   - oidc_provider_arn
//   - node_security_group_id
//   - vpc_id
//   - shared_tags
//
// See main.tf lines 157-191 for output definitions.
//
// ============================================================================
