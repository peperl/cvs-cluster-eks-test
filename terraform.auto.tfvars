aws_region = "us-east-1"

vpc_id = "vpc-0123456789abcdef0"

eks_primary_subnet_ids = [
  "subnet-0123456789abcdef0",
  "subnet-1123456789abcdef0",
  "subnet-2123456789abcdef0"
]

shared_tags = {
  application-name   = "My Application"
  application-owner  = "owner@example.com"
  it-technical-owner = "tech@example.com"
  version            = "2022-03-30"
}

k8s_version = "1.35"

kms_key_arn = ""

api_ingress_prefix_list_ids = []

suffix_override = 0

enable_cluster_creator_admin_permissions = true
