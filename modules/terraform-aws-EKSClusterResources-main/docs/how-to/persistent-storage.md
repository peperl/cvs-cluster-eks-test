# How To: Use Persistent Storage

Provision persistent volumes for your Kubernetes workloads using the storage CSI drivers available on cvs EKS clusters.

**Prerequisite**: Cluster access working ([setup-cluster-access.md](setup-cluster-access.md))

---

## Storage Options at a Glance

| Driver | Access Mode | Use case | Enabled by default |
|--------|-------------|----------|--------------------|
| EBS CSI (`cvs-gp3-encrypted`) | ReadWriteOnce | Single-pod stateful workloads, databases | ✅ Yes |
| EFS CSI (`cvs-efs`) | ReadWriteMany | Shared storage across pods/AZs | ❌ `enable_efs_csi_driver = true` |
| S3 Mountpoint | ReadWriteMany | Large object storage, ML datasets | ❌ `enable_s3_csi_driver = true` |
| Secrets Manager CSI | ReadOnly (volume) | Inject secrets as files or env vars | ❌ `enable_secrets_store_aws_provider = true` |

---

## EBS — ReadWriteOnce (default)

The EBS CSI Driver is installed on every cluster. The `cvs-gp3-encrypted` StorageClass provisions encrypted gp3 EBS volumes on demand.

> **EBS volumes are AZ-scoped.** A pod can only mount an EBS volume in the same AZ the volume was created in. Use `single_az_node_group = true` in your node group config to ensure pods and volumes land in the same AZ. See the [AZ selection guide](../explanation/availability-zone-selection.md).
>
> AWS EBS CSI Driver: https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: ebs-claim
  namespace: app
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: cvs-gp3-encrypted
  resources:
    requests:
      storage: 20Gi
```

---

## EFS — ReadWriteMany

EFS allows multiple pods across different AZs to mount the same volume simultaneously. This is its primary advantage over EBS.

### 1. Enable the driver

```hcl
# in your EKSClusterResources module
enable_efs_csi_driver = true
```

See `examples/efs-csi-driver/` for a complete working Terraform example.

### 2. Create an EFS file system

Use the [terraform-aws-EFS](https://github.com/cvs/terraform-aws-EFS) Building Block. The critical requirement is that the EFS mount targets use a security group that allows NFS (port 2049) inbound from the EKS nodes — use the `node_security_group_id` output from your EKSCluster workspace:

```hcl
# examples/efs-csi-driver/efs.tf
module "efs" {
  source  = "app.terraform.io/cvs/EFS/aws"
  version = "~> 2.0"

  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  source_security_group_ids = [
    { source_security_group_id = "<node_security_group_id from EKSCluster outputs>" }
  ]

  shared_tags = local.shared_tags
}
```

The `id` output of this module is the EFS file system ID (format: `fs-xxxxxxxxxxxxxxxxx`).

### 3. Create the PersistentVolume and PVC

EFS uses **static provisioning** — you create the PV manually pointing at your file system ID.
See `demo-app/efs/` for working manifests. Key points:

```yaml
# pv.yaml
spec:
  accessModes:
    - ReadWriteMany        # EFS supports concurrent multi-pod, multi-AZ mounts
  storageClassName: cvs-efs
  csi:
    driver: efs.csi.aws.com
    volumeHandle: fs-1234567890abcdefg   # from terraform-aws-EFS `id` output
```

> PersistentVolumes are cluster-scoped resources — they cannot be created with `kubectl` from a local machine without elevated permissions. Apply them via your [CI/CD pipeline](cicd-github-actions.md).

AWS EFS CSI Driver docs: https://docs.aws.amazon.com/eks/latest/userguide/efs-csi.html

---

## S3 Mountpoint — Object Storage as a Filesystem

Mount an S3 bucket as a directory inside your container. Good for large datasets, ML model artefacts, and write-once/read-many workloads.

> S3 Mountpoint has different semantics from a POSIX filesystem — sequential writes and appends are supported, but **random writes and renames are not**. Review the [Mountpoint for Amazon S3 documentation](https://docs.aws.amazon.com/AmazonS3/latest/userguide/mountpoint.html) before using for application storage.

### 1. Enable the driver

```hcl
enable_s3_csi_driver = true
```

See `examples/s3-csi-driver/` for a complete working Terraform example.

### 2. Create an S3 bucket

Use the [terraform-aws-S3](https://github.com/cvs/terraform-aws-S3) Building Block. The `id` (or `bucket`) output is the bucket name you will reference in the PersistentVolume.

```hcl
# examples/s3-csi-driver/s3.tf
module "aws_s3_bucket" {
  source  = "app.terraform.io/cvs/S3/aws"
  version = "~> 4.0"

  purpose     = "myapp-data"
  shared_tags = local.shared_tags
}
```

### 3. Create the PersistentVolume and PVC

S3 also uses static provisioning. See `demo-app/s3/` for working manifests:

```yaml
# pv.yaml (key fields)
spec:
  accessModes:
    - ReadWriteMany
  storageClassName: ""          # static provisioning — no StorageClass
  mountOptions:
    - allow-delete
    - region us-east-1          # replace with your bucket's region
    - prefix data/              # S3 key prefix pods will see as root
  csi:
    driver: s3.csi.aws.com
    volumeHandle: my-pv         # arbitrary unique string
    volumeAttributes:
      bucketName: my-bucket     # from terraform-aws-S3 `id` output
```

AWS S3 Mountpoint docs: https://docs.aws.amazon.com/AmazonS3/latest/userguide/mountpoint.html

---

## Secrets Manager CSI — Inject Secrets as Files or Env Vars

Mount AWS Secrets Manager secrets directly into pods as files, with optional sync to Kubernetes Secret objects for use as environment variables.

### 1. Enable the driver

```hcl
enable_secrets_store_aws_provider = true
namespace_for_secrets_manager     = "app"        # namespace where secrets will be used
secrets_manager_arn                = "arn:aws:secretsmanager:..."
kms_key_arn_for_secrets_manager    = "arn:aws:kms:..."  # if secret uses a CMK
```

### 2. Create a SecretProviderClass

See `demo-app/secrets-manager/SecretProviderClass.yml` for a working example. Pods must use the `secrets-provider-aws` service account (created automatically by the module) to get IAM access via IRSA.

```yaml
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
metadata:
  name: my-secret
  namespace: app
spec:
  provider: aws
  parameters:
    objects: |
      - objectName: "arn:aws:secretsmanager:us-east-1:123456789:secret:myapp/db-password"
        objectAlias: db-password
```

### 3. Mount in your Deployment

See `demo-app/secrets-manager/nginx-demo.yml` for a complete example.

AWS Secrets Store CSI Driver docs: https://docs.aws.amazon.com/secretsmanager/latest/userguide/integrating_csi_driver.html

---

## References

- [Known Error Database (KEDB)](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
  - [Bottlerocket incompatible instance type](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-bottlerocket-incompatible-instance-type.md)
  - [VPC CNI resource adoption error](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/aws/eks-vpc-cni-resource-adoption-error.md)

- [Kubernetes: Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Kubernetes: Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- [AWS EBS CSI Driver](https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html)
- [AWS EFS CSI Driver](https://docs.aws.amazon.com/eks/latest/userguide/efs-csi.html)
- [Mountpoint for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/mountpoint.html)
- [AWS Secrets Store CSI Driver](https://docs.aws.amazon.com/secretsmanager/latest/userguide/integrating_csi_driver.html)
- [terraform-aws-EFS Building Block](https://github.com/cvs/terraform-aws-EFS)
- [terraform-aws-S3 Building Block](https://github.com/cvs/terraform-aws-S3)
