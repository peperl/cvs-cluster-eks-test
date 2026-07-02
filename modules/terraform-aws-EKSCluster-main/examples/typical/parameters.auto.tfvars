# Use this file to provide values for variables setup in variables.tf
# Adjust/uncomment as necessary

primary_region = "us-east-1"

# Tags to apply to all AWS resources managed by this terraform workspace
# See the shared_tags variable in variables.tf for documentation
shared_tags = {
  "apms-id"            = "APMS-12345"                 // APMS ID as set in LeanIX
  "application-name"   = "My LeanIX Application Name" // LeanIX AppName with invalid characters removed
  "application-owner"  = "name.surname@takeda.com"    // Must be Application Manager in LeanIX Subscriptions
  "it-technical-owner" = "name.surname@takeda.com"    // One of Subject Matter Expert or Solutions Architect in LeanIX Subscriptions
  "asec-tier"          = "at"                         // One of ['at', 'wt', 'dt']
  "environment-id"     = "dev"                        // One of ['dev', 'test', 'prod']. Note the longer forms of `test` and `prod`.
  "is-multi-tenant"    = "false"                      // Typically "false" unless this is a SaaS application
  "ops-exclude-patch"  = "S1"                         // One of S1..S6 or an RITM or IRM Number
  "recovery-tier"      = "Tier 4"                     // As set in the LeanIX ServiceNow-Integration section
  "service-ci-id"      = "BSN12345678"                // Derive this from the ServiceNow CI for the Service Environment
  "version"            = "2022-03-30"                 // Is always 2022-03-30 for Tagging Standard v3.x
}
