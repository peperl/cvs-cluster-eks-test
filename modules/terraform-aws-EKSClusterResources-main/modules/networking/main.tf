# Retrieve VPC metadata
data "aws_vpc" "shr_vpc" {
  id = var.vpc_id
}

# We identify the ids of the web subnets
data "aws_subnets" "web_subnets" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.shr_vpc.id]
  }
  filter {
    name   = "tag:Name"
    values = ["${data.aws_vpc.shr_vpc.tags.Name}-web-az*", "${data.aws_vpc.shr_vpc.tags.Name}-pri-az*"]
  }
}

# The below section will ensure web subnets are tagged properly
resource "aws_ec2_tag" "internal_elb_tag" {
  for_each    = toset(data.aws_subnets.web_subnets.ids)
  resource_id = each.value
  key         = "kubernetes.io/role/internal-elb"
  value       = "1"
}
