terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      // NOTE: Users are now recommended to explicitly set the version of this
      // provider to be "~> 6.11" to newer version and fail early if
      // older building blocks that do not support this version are used.
      //
      // As this version contains breaking changes, new versions of the
      // cvs Building Blocks modules will be released to support this
      // and as such you must update your IaC to select these newer releases.
      //
      // Please see the hashicorp/aws upgrade documentation for more details:
      // https://cvs.atlassian.net/wiki/x/joFvgAE
      version = "~> 6.15"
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
      // Uncomment and adjust to setup the ability for 'terraform plan' at the CLI
      // to invoke runs in the workspace.
      // NOTE: This will not permit 'terraform apply' as that must still be done
      // via a git commit and the VCS workflow.

      // Take this from the URL of the TFE workspace e.g. given this workspace URL
      // https://app.terraform.io/app/cvs/workspaces/tec-ent-abc-dev-12345-My-Workspace
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }

}
