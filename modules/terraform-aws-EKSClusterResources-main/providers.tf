terraform {
  required_version = ">= 1.8"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.11"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }

    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }

    wiz = {
      version = "~> 1.8"
      source  = "tf.app.wiz.io/wizsec/wiz"
    }

    tfe = {
      source  = "hashicorp/tfe"
      version = "~> 0.55"
    }

    aap = {
      source  = "ansible/aap"
      version = "1.4.0"
    }
  }
}

provider "tfe" {
  hostname = "app.terraform.io"
}

provider "wiz" {
  client_id = var.wiz_client_id
  secret    = var.wiz_secret
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.EKSCluster.endpoint
  token                  = data.aws_eks_cluster_auth.EKSCluster.token
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.EKSCluster.certificate_authority[0].data)
}

provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.EKSCluster.endpoint
    token                  = data.aws_eks_cluster_auth.EKSCluster.token
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.EKSCluster.certificate_authority[0].data)
  }
}

provider "aap" {
  host                 = "https://aap.ent.example.com"
  username             = "TF-POC"
  password             = var.app_secret
  insecure_skip_verify = true
}
