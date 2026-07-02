config {
  # Enable automatic module inspection for complete validation
  call_module_type = "all"

  # Force the use of remote modules to ensure compatibility
  force = false

  # Disable colors in output for CI/CD environments
  disabled_by_default = false
}

# AWS plugin for provider-specific rules (minimal version)
plugin "aws" {
  enabled = true
  version = "0.35.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# Only enable the most stable core Terraform rules with appropriate severity
rule "terraform_comment_syntax" {
  enabled = false  # Disabled - too aggressive about // vs # comments
}

rule "terraform_deprecated_interpolation" {
  enabled = true
}

rule "terraform_required_providers" {
  enabled = true  # Important: should fail for security/compatibility
}

rule "terraform_required_version" {
  enabled = false  # Disabled for building blocks - modules should be flexible about Terraform versions
}

rule "terraform_unused_declarations" {
  enabled = false  # Disabled - can be noisy during development
}

# Disable rules that may not be applicable for building blocks
rule "terraform_workspace_remote" {
  enabled = false
}

# Minimal AWS rules - only the most universally stable ones
# Most AWS-specific rules are disabled to avoid version conflicts