# Note: shared_tags is defined in shared-tags.tf

# This S3 bucket is created using the cvs S3 building block.
# The bucket `id` output (bucket name) is what you need for the Kubernetes
# PersistentVolume manifest (demo-app/s3/pv.yaml → volumeAttributes.bucketName).
#
# If you are using a workspace output to pass the bucket name to the data plane,
# add an output here:
#
#   output "s3_bucket_name" {
#     value = module.aws_s3_bucket.id
#   }
#
# Then in the PV manifest set: bucketName: <value of that output>
# See: https://github.com/cvs/terraform-aws-S3

module "aws_s3_bucket" {
  source  = "app.terraform.io/cvs/S3/aws"
  version = "~> 4.0"

  purpose = "testbucket" # Purpose of the bucket. It will be part of the bucket name

  shared_tags = local.shared_tags
}
