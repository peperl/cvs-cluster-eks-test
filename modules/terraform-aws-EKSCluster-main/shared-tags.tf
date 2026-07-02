locals {
  // These overlay the var.shared_tags input variable with workspace defaults.
  // Passing this collection to building blocks ensures the correct tagging values
  // are used when constructing cloud resource names.
  shared_tags = var.shared_tags

  # tflint-ignore: terraform_unused_declarations
  tec_account = lookup(local.shared_tags, "tec-account", "")

  # tflint-ignore: terraform_unused_declarations
  # tflint-ignore: terraform_unused_declarations
  # tflint-ignore: terraform_unused_declarations
  terraform_workspace = var.terraform_workspace

  # tflint-ignore: terraform_unused_declarations
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  # tflint-ignore: terraform_unused_declarations
  region_code = local.region_map[local.region].code
  region_map = {
    us-east-1 = {
      region = "us-east-1"
      code   = "USVGA"
      net    = "nam"
    }
    us-west-2 = {
      region = "us-west-2"
      code   = "USORE"
      net    = "nam"
    }
    ap-northeast-1 = {
      region = "ap-northeast-1"
      code   = "JPTYO"
      net    = "apa"
    }
    ap-southeast-1 = {
      region = "ap-southeast-1"
      code   = "SGSIN"
      net    = "apa"
    }
    eu-central-1 = {
      region = "eu-central-1"
      code   = "DEFRA"
      net    = "eur"
    }
    eu-west-1 = {
      region = "eu-west-1"
      code   = "IEDUB"
      net    = "eur"
    }
    ap-southeast-3 = {
      region = "ap-southeast-3"
      code   = "IDJKT"
      net    = "apa"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

variable "shared_tags" {
  type        = map(string)
  description = <<-EOT
  A map of the AWS resource tags to apply to all AWS resources within this

  Example:

  shared_tags = {
    "application-name"   = "My Application Name"  // Application Name
    "application-owner"  = "john.doe@cvs.com"  // Must be valid email address
    "it-technical-owner" = "jane.doe@cvs.com"  // Must be valid email address
    "recovery-tier"      = "Tier 3"               // Tier 1-4 recovery tier tag
    "version"            = "2022-03-30"           // Version 3 of AWS Tagging Standard
  }
  EOT
}

variable "terraform_workspace" {
  type        = string
  default     = ""
  description = <<-EOT
  **(Internal Use Only)** Do not set unless strictly required.
  The name of the Terraform Enterprise Workspace for use in the contexts where
  `terraform.workspace` is unset or needs to be overridden
  (e.g. terratest, sandboxes, terraform validate, etc)
  EOT
}
