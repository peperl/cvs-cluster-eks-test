locals {
  # The EFS CSI driver requires a security group that allows NFS inbound traffic
  # (port 2049) from the EKS worker nodes. The easiest way to achieve this is to
  # use the node security group created by the EKSCluster building block — it is
  # available as the `node_security_group_id` output of your control plane workspace.
  #
  # Read the node security group ID from the EKSCluster TFC workspace outputs:
  #
  #   data "tfe_outputs" "eks_cluster" {
  #     organization = "cvs"
  #     workspace    = "myapp-dev-Resources"  # your EKSCluster workspace
  #   }
  #   node_sg_id = data.tfe_outputs.eks_cluster.values.clusters["cluster1"].node_security_group_id
  #
  # For simplicity this example uses a placeholder — replace with the real value.
  # See: https://github.com/cvs/terraform-aws-EKSCluster#output_node_security_group_id
  vpc_security_group_ids = ["sg-0123456789abcdefg"] # replace with node_security_group_id from EKSCluster outputs
  # Note: shared_tags is defined in shared-tags.tf
}

module "efs" {
  source  = "app.terraform.io/cvs/EFS/aws"
  version = "v2.0.0"

  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  source_security_group_ids = [
    for sg_id in local.vpc_security_group_ids : {
      source_security_group_id = sg_id
    }
  ]

  shared_tags = local.shared_tags
}
