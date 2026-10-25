aws_region = "us-east-1"

vpc_id     = "vpc-02b9172cf6e30cb77"

eks_primary_subnet_ids = [
  "subnet-085e7121e511a4479",
  "subnet-01440b10dc73ace6d"
]

shared_tags = {
  application-name   = "Vault Cluster"
  application-owner  = "owner@example.com"
  it-technical-owner = "tech@example.com"
  version            = "2022-03-30"
}

k8s_version = "1.35"

kms_key_arn = ""

api_ingress_prefix_list_ids = []

endpoint_public_access_cidrs = ["143.105.17.130/32"]

suffix_override = 0

enable_cluster_creator_admin_permissions = true
