locals {
  eks_kms_key_arn = var.kms_key_arn != "" ? var.kms_key_arn : null

  api_ingress_rule = var.api_ingress_prefix_list_ids != [] ? {
    api_ingress = {
      description     = "Allow communication from trusted network prefixes to cluster API"
      protocol        = "tcp"
      from_port       = 443
      to_port         = 443
      type            = "ingress"
      prefix_list_ids = var.api_ingress_prefix_list_ids
    }
  } : {}
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.10"

  addons = {
    eks-pod-identity-agent = {
      before_compute = true
    }
    vpc-cni = {
      before_compute              = true
      most_recent                 = true
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    kube-proxy = {
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
      most_recent                 = true
    }
  }

  authentication_mode                      = "API_AND_CONFIG_MAP"
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions ? true : false
  deletion_protection                      = false
  name                                     = local.cluster_name
  kubernetes_version                       = var.k8s_version
  endpoint_private_access                  = true
  endpoint_public_access                   = length(var.endpoint_public_access_cidrs) > 0
  endpoint_public_access_cidrs             = var.endpoint_public_access_cidrs

  create_kms_key = false
  encryption_config = local.eks_kms_key_arn != null ? {
    provider_key_arn = local.eks_kms_key_arn
    resources        = ["secrets"]
  } : null

  enabled_log_types = [
    "audit",
    "api",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  create_iam_role                              = true
  create_cloudwatch_log_group                  = false
  enable_irsa                                  = true
  create_node_security_group                   = true
  node_security_group_enable_recommended_rules = true
  node_security_group_additional_rules         = var.node_security_group_additional_rules

  security_group_additional_rules = merge(var.node_security_group_additional_rules, local.api_ingress_rule)

  subnet_ids = var.eks_primary_subnet_ids
  vpc_id     = var.vpc_id

  eks_managed_node_groups = {
    default = {
      name           = "default"
      instance_types = [var.node_group_instance_type]
      min_size       = var.node_group_min_size
      max_size       = var.node_group_max_size
      desired_size   = var.node_group_desired_size
      capacity_type  = "ON_DEMAND"
      subnet_ids     = var.eks_primary_subnet_ids
      labels = {
        workload = "general"
      }
    }
  }

  tags = merge(local.shared_tags, {
    "fm-sec-policy" = "true"
    "fm-sec-tier"   = "tier-0"
  })
}

locals {
  managed_node_group_name           = "default"
  node_group_autoscaling_group_name = try(module.eks.eks_managed_node_groups_autoscaling_group_names[0], null)
}

data "archive_file" "node_scaler" {
  count       = var.enable_scheduled_node_scaling ? 1 : 0
  type        = "zip"
  source_file = "${path.module}/assets/lambda/node_scaler.py"
  output_path = "${path.module}/assets/lambda/node_scaler.zip"
}

resource "aws_iam_role" "node_scaler" {
  count = var.enable_scheduled_node_scaling ? 1 : 0
  name  = "${module.eks.cluster_name}-node-scaler"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = local.shared_tags
}

resource "aws_iam_role_policy" "node_scaler" {
  count = var.enable_scheduled_node_scaling ? 1 : 0
  name  = "${module.eks.cluster_name}-node-scaler-policy"
  role  = aws_iam_role.node_scaler[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:UpdateAutoScalingGroup"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "node_scaler_basic" {
  count      = var.enable_scheduled_node_scaling ? 1 : 0
  role       = aws_iam_role.node_scaler[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "node_scaler" {
  count            = var.enable_scheduled_node_scaling ? 1 : 0
  filename         = data.archive_file.node_scaler[0].output_path
  function_name    = "${module.eks.cluster_name}-node-scaler"
  role             = aws_iam_role.node_scaler[0].arn
  handler          = "node_scaler.handler"
  runtime          = "python3.12"
  timeout          = 30
  source_code_hash = data.archive_file.node_scaler[0].output_base64sha256

  tags = local.shared_tags
}

resource "aws_lambda_permission" "scale_down" {
  count         = var.enable_scheduled_node_scaling ? 1 : 0
  statement_id  = "AllowExecutionFromEventBridgeScaleDown"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.node_scaler[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.scale_down[0].arn
}

resource "aws_lambda_permission" "scale_up" {
  count         = var.enable_scheduled_node_scaling ? 1 : 0
  statement_id  = "AllowExecutionFromEventBridgeScaleUp"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.node_scaler[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.scale_up[0].arn
}

resource "aws_cloudwatch_event_rule" "scale_down" {
  count               = var.enable_scheduled_node_scaling ? 1 : 0
  name                = "${module.eks.cluster_name}-scale-down"
  description         = "Scale the EKS managed node group down to zero at 6 PM"
  schedule_expression = "cron(0 18 ? * * *)"
  tags                = local.shared_tags
}

resource "aws_cloudwatch_event_rule" "scale_up" {
  count               = var.enable_scheduled_node_scaling ? 1 : 0
  name                = "${module.eks.cluster_name}-scale-up"
  description         = "Scale the EKS managed node group back to one node at 9 AM"
  schedule_expression = "cron(0 9 ? * * *)"
  tags                = local.shared_tags
}

resource "aws_cloudwatch_event_target" "scale_down" {
  count     = var.enable_scheduled_node_scaling ? 1 : 0
  rule      = aws_cloudwatch_event_rule.scale_down[0].name
  target_id = "scale-down"
  arn       = aws_lambda_function.node_scaler[0].arn

  input = jsonencode({
    autoscaling_group_name = local.node_group_autoscaling_group_name
    desired_capacity       = 0
    min_size               = 0
    max_size               = 1
  })
}

resource "aws_cloudwatch_event_target" "scale_up" {
  count     = var.enable_scheduled_node_scaling ? 1 : 0
  rule      = aws_cloudwatch_event_rule.scale_up[0].name
  target_id = "scale-up"
  arn       = aws_lambda_function.node_scaler[0].arn

  input = jsonencode({
    autoscaling_group_name = local.node_group_autoscaling_group_name
    desired_capacity       = 1
    min_size               = 1
    max_size               = 1
  })
}
