# Validation resource for availability zone and subnet configuration
resource "null_resource" "validate_az_config" {
  lifecycle {
    precondition {
      condition = length(local.effective_subnet_ids) > 0
      error_message = <<-EOT
        No subnets found for node group '${var.node_key}'.
        ${local.target_az != null && local.target_az != "" ?
      "Availability zone '${local.target_az}' was specified, but no subnets exist in this AZ. Available AZs from your subnets: ${join(", ", local.available_azs)}." :
    "No valid subnets were provided."}
        Please ensure:
        1. The specified availability_zone exists in your AWS region
        2. Subnets are configured in the target availability zone
        3. The subnet_ids variable contains valid subnet IDs
      EOT
  }

  precondition {
    condition = (
      local.target_az == null ||
      local.target_az == "" ||
      try(contains(local.available_azs, local.target_az), false)
    )
    error_message = <<-EOT
        The specified availability_zone '${coalesce(local.target_az, "null")}' does not exist in any of the provided subnets.
        Available availability zones from your subnets: ${join(", ", local.available_azs)}.
        Please specify one of the available zones or leave availability_zone empty to use all zones.
      EOT
  }
}
}

module "eks_managed_node_groups" {
  source  = "terraform-aws-modules/eks/aws//modules/eks-managed-node-group"
  version = "21.4.0"

  depends_on = [null_resource.ami_policy_guard, null_resource.validate_az_config]

  cluster_name = var.cluster_name

  name = (var.node_group_config.node_group_name_override == null ? (join(
    "",
    [
      var.cluster_name,
      var.node_group_config.capacity_type == "ON_DEMAND" ? "-D-NG-" : "-S-NG-",
      local.ami_node_name,
      var.node_key
    ]
  )) : var.node_group_config.node_group_name_override)
  use_name_prefix = false

  vpc_security_group_ids = concat(var.vpc_security_group_ids, var.node_group_config.additional_node_security_group_ids)

  create_iam_role            = false
  iam_role_arn               = var.iam_role_arn
  iam_role_attach_cni_policy = false

  subnet_ids = var.node_group_config.single_az_node_group ? [element(local.effective_subnet_ids, 0)] : local.effective_subnet_ids

  min_size     = var.node_group_config.minimum_size
  max_size     = var.node_group_config.maximum_size
  desired_size = var.node_group_config.desired_size

  labels = var.node_group_config.labels
  taints = var.node_group_config.taints

  create_launch_template = true
  launch_template_name = join(
    "",
    [
      var.cluster_name,
      var.node_group_config.capacity_type == "ON_DEMAND" ? "-D-NG-" : "-S-NG-",
      local.ami_node_name,
      var.node_key
    ]
  )
  launch_template_use_name_prefix = false
  launch_template_tags            = merge(var.shared_tags, { tf_dependency = "${null_resource.dependency_getter.id}" })

  block_device_mappings = local.use_bottlerocket ? {
    xvda = {
      device_name = "/dev/xvda"
      ebs = {
        encrypted   = true
        kms_key_id  = var.ebs_key
        volume_type = "gp3"
        volume_size = 4 # Fixed value (Bottlerocket AMIs commonly use ~4 GiB for root EBS size.)
      }
    },
    xvdb = {
      device_name = "/dev/xvdb"
      ebs = {
        encrypted   = true
        kms_key_id  = var.ebs_key
        volume_type = "gp3"
        volume_size = var.node_group_config.disk_size
      }
    }
    } : {
    xvda = {
      device_name = "/dev/xvda"
      ebs = {
        encrypted   = true
        kms_key_id  = var.ebs_key
        volume_type = "gp3"
        volume_size = var.node_group_config.disk_size
      }
    }
  }

  # --- AMI logic ---
  ami_id   = var.node_group_config.ami_id == null ? local.ami_id : var.node_group_config.ami_id
  ami_type = local.is_custom_linux ? "CUSTOM" : var.node_group_config.ami_type

  kubernetes_version   = local.ami_id != "" ? null : var.eks_cluster_version
  cluster_auth_base64  = var.cluster_auth_base64
  cluster_endpoint     = var.cluster_endpoint
  cluster_service_cidr = var.eks_cluster_service_ipv4_cidr

  # --- User data / bootstrap ---
  enable_bootstrap_user_data = local.enable_linux_bootstrap
  pre_bootstrap_user_data    = local.pre_bootstrap_user_data
  post_bootstrap_user_data   = local.ami_id != "" ? "mount -o remount,noexec /dev/shm" : ""

  capacity_type  = var.node_group_config.capacity_type
  instance_types = var.node_group_config.instance_types
  tags           = merge(var.shared_tags, { tf_dependency = "${null_resource.dependency_getter.id}" })
}

# --- Dependency resources ---
resource "null_resource" "dependency_setter" {
  depends_on = [module.eks_managed_node_groups]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_vpc-cni)}"
  }
}

# Guardrails for Kubernetes versions
resource "null_resource" "ami_policy_guard" {
  triggers = {
    eks_cluster_version = var.eks_cluster_version
    ami_type            = var.node_group_config.ami_type
    ami_id_set          = tostring(var.node_group_config.ami_id != null)
  }

  lifecycle {
    # 1) Custom/Golden AMI path must be <= 1.31
    precondition {
      condition = !(
        (var.node_group_config.ami_type == "CUSTOM" || var.node_group_config.ami_id != null)
        && local.k8s_minor >= 32
      )
      error_message = "Custom/Golden AMIs are only supported up to Kubernetes 1.31. For 1.32+ use Bottlerocket."
    }

    # 2) For 1.32+, enforce Bottlerocket type and no ami_id
    precondition {
      condition = local.k8s_minor < 32 || (
        contains([
          "BOTTLEROCKET_x86_64",
          "BOTTLEROCKET_ARM_64",
          "BOTTLEROCKET_x86_64_NVIDIA",
          "BOTTLEROCKET_ARM_64_NVIDIA"
        ], var.node_group_config.ami_type)
        && var.node_group_config.ami_id == null
      )
      error_message = "For Kubernetes 1.32 and newer: use a Bottlerocket ami_type and do not set ami_id."
    }
    # 3) For < 1.32, *disallow* Bottlerocket (this is the new restriction)
    precondition {
      condition     = local.k8s_minor >= 32 || !startswith(var.node_group_config.ami_type, "BOTTLEROCKET_")
      error_message = "Bottlerocket AMIs are only allowed for Kubernetes 1.32+. Set a non-Bottlerocket ami_type (or CUSTOM) for < 1.32."
    }
  }
}

# Validation for availability zone selection
resource "null_resource" "az_validation" {
  count = local.target_az != null && local.target_az != "" ? 1 : 0

  depends_on = [
    data.aws_subnet.selected,
    data.aws_availability_zones.available
  ]

  lifecycle {
    # Validate that the specified AZ exists in the region
    precondition {
      condition     = contains(data.aws_availability_zones.available.names, local.target_az)
      error_message = "Availability zone '${local.target_az}' does not exist in the current AWS region or is not available. Available AZs: ${join(", ", data.aws_availability_zones.available.names)}"
    }

    # Validate that at least one subnet exists in the target AZ
    precondition {
      condition     = length(local.effective_subnet_ids) > 0
      error_message = "No subnets found in availability zone '${local.target_az}'. Please ensure subnets exist in the specified AZ or remove the availability_zone parameter."
    }
  }
}

locals {
  target_az = try(var.node_group_config.availability_zone, null) # Target AZ for this node group (optional)

  # Get all unique AZs from provided subnets for validation
  available_azs = distinct([for s in data.aws_subnet.selected : s.availability_zone])

  # Filter subnets by AZ if target_az is set, otherwise use all
  effective_subnet_ids = (
    local.target_az != null && local.target_az != "" ?
    [
      for s in data.aws_subnet.selected :
      s.id
      if s.availability_zone == local.target_az
    ] :
    var.subnet_ids
  )

  computed_ami_type = var.node_group_config.ami_type
  k8s_minor         = try(tonumber(split(".", var.eks_cluster_version)[1]), 0)

  use_bottlerocket = (local.k8s_minor >= 32) && (local.ami_id == "") && startswith(local.computed_ami_type, "BOTTLEROCKET_")

  ami_id = (
    local.computed_ami_type == "CUSTOM" && length(data.aws_ssm_parameter.custom_image_id) > 0 ?
    data.aws_ssm_parameter.custom_image_id[0].value :
    (
      var.node_group_config.ami_id != null ?
      var.node_group_config.ami_id :
      ""
    )
  )

  ami_node_name = (
    var.node_group_config.ami_id == null ?
    replace(join("", [local.computed_ami_type, "-"]), "_", "-") :
    "CUSTOM-"
  )

  is_custom_linux = !local.use_bottlerocket && (
    var.node_group_config.ami_id != null || local.computed_ami_type == "CUSTOM"
  )

  enable_linux_bootstrap  = local.is_custom_linux ? true : false
  pre_bootstrap_user_data = local.use_bottlerocket ? lookup(local.ami_type_user_data, local.computed_ami_type, "") : (local.is_custom_linux ? local.linux_bootstrap_user_data : lookup(local.ami_type_user_data, local.computed_ami_type, ""))

  linux_bootstrap_user_data = <<-EOT
    #!/bin/bash
    /etc/eks/bootstrap.sh ${var.cluster_name}
  EOT

  bottlerocket_user_data = <<-EOT
    [settings.kernel]
    lockdown = "integrity"

    [settings.kernel.sysctl]
    "net.ipv4.conf.all.send_redirects" = "0"
    "net.ipv4.conf.default.send_redirects" = "0"
    "net.ipv4.conf.all.accept_redirects" = "0"
    "net.ipv4.conf.default.accept_redirects" = "0"
    "net.ipv6.conf.all.accept_redirects" = "0"
    "net.ipv6.conf.default.accept_redirects" = "0"
    "net.ipv4.conf.all.secure_redirects" = "0"
    "net.ipv4.conf.default.secure_redirects" = "0"
    "net.ipv4.conf.all.log_martians" = "1"
    "net.ipv4.conf.default.log_martians" = "1"

    [settings.host-containers.admin]
    enabled = false

    [settings.host-containers.control]
    enabled = true
  EOT

  nvidia_bottlerocket_user_data = <<-EOT
    [settings.kernel.sysctl]
    "net.ipv4.conf.all.send_redirects" = "0"
    "net.ipv4.conf.default.send_redirects" = "0"
    "net.ipv4.conf.all.accept_redirects" = "0"
    "net.ipv4.conf.default.accept_redirects" = "0"
    "net.ipv6.conf.all.accept_redirects" = "0"
    "net.ipv6.conf.default.accept_redirects" = "0"
    "net.ipv4.conf.all.secure_redirects" = "0"
    "net.ipv4.conf.default.secure_redirects" = "0"
    "net.ipv4.conf.all.log_martians" = "1"
    "net.ipv4.conf.default.log_martians" = "1"

    [settings.host-containers.admin]
    enabled = false

    [settings.host-containers.control]
    enabled = true
  EOT

  ami_type_user_data = {
    BOTTLEROCKET_ARM_64        = local.bottlerocket_user_data
    BOTTLEROCKET_x86_64        = local.bottlerocket_user_data
    BOTTLEROCKET_ARM_64_NVIDIA = local.nvidia_bottlerocket_user_data
    BOTTLEROCKET_x86_64_NVIDIA = local.nvidia_bottlerocket_user_data
  }

  ami_arch_type_map = {
    BOTTLEROCKET_ARM_64        = "arm64"
    BOTTLEROCKET_x86_64        = "x86_64"
    BOTTLEROCKET_ARM_64_NVIDIA = "arm64"
    BOTTLEROCKET_x86_64_NVIDIA = "x86_64"
  }

  ami_type_map = {
    BOTTLEROCKET_ARM_64        = "aws-k8s-${var.eks_cluster_version}"
    BOTTLEROCKET_x86_64        = "aws-k8s-${var.eks_cluster_version}"
    BOTTLEROCKET_ARM_64_NVIDIA = "aws-k8s-${var.eks_cluster_version}-nvidia"
    BOTTLEROCKET_x86_64_NVIDIA = "aws-k8s-${var.eks_cluster_version}-nvidia"
  }
}

data "aws_ssm_parameter" "custom_image_id" {
  count = var.node_group_config.ami_id == null && local.computed_ami_type == "CUSTOM" ? 1 : 0
  name  = "/tec/golden-ami/EKSAL2-${var.eks_cluster_version}/ami-id"
}
