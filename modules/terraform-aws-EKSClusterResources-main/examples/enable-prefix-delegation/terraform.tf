terraform {
  required_version = ">= 1.8"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.3"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "cvs"
    workspaces {
      name = "tec-ent-abc-dev-12345-My-Workspace"
    }
  }
}
