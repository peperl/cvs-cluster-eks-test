// ============================================================================
// TERRAFORM CONFIGURATION
// ============================================================================
//
// This file configures Terraform providers and backend for the EKS cluster
// control plane workspace.
//
// ⚠️  REQUIRED: Update the workspace name below before running terraform init
//
// ============================================================================

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      // NOTE: EKSCluster module v5.0+ requires AWS provider v6.23+
      // This version contains breaking changes from v5.x
      //
      // For upgrade documentation, see:
      // https://cvs.atlassian.net/wiki/x/joFvgAE
      version = "~> 6.23"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      // ────────────────────────────────────────────────────────────────────
      // ⚠️  REQUIRED: Update workspace name before terraform init
      // ────────────────────────────────────────────────────────────────────
      //
      // This is the CONTROL PLANE workspace created via Harness IDP workflow.
      //
      // To find your workspace name:
      //   1. Go to https://app.terraform.io/app/cvs/workspaces
      //   2. Find your control plane workspace (e.g., *-Resources)
      //   3. Copy the exact workspace name
      //
      // Workspace naming pattern:
      //   tec-<org_n1>-<org_n2>-<env>-<apms_id>-Resources
      //
      // Example:
      //   tec-ent-myapp-dev-12345-Resources
      //
      // Important:
      //   - This is for the CONTROL PLANE workspace (EKSCluster module)
      //   - You'll need a SECOND workspace for cluster resources later
      //     (see EKSClusterResources module documentation)
      //
      // For detailed instructions:
      // https://github.com/cvs/terraform-aws-EKSCluster/blob/main/Intro.md#step-4-verify-workspace-configuration
      //
      // ────────────────────────────────────────────────────────────────────

      name = "tec-ent-abc-dev-12345-Resources" // ⚠️ UPDATE THIS
    }
  }
}
