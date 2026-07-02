primary_region = "us-east-1"

// ============================================================================
// EKS-SPECIFIC CONFIGURATION
// ============================================================================

vpc_id = "vpc-0539fec565bxxxxxx"


k8s_version = "1.31" // Recommended for new clusters (coordinate with AIDE Engineering)

// ============================================================================
// SHARED TAGS CONFIGURATION
// ============================================================================
//
// NOTE: Shared tags are defined in shared-tags.tf using the var.shared_tags
//       variable. Update shared-tags.tf to modify your tags.
//
//       This file (parameters.auto.tfvars) is for setting the tag VALUES.
//       The module call in main.tf uses: shared_tags = local.shared_tags
//
// See shared-tags.tf for tag definitions and validation.
// ============================================================================

shared_tags = {
}
