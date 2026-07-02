# EFS CSI driver

This directory contains basic examples of how to attach EFS volume to kubernetes using EFS CSI driver.

EFS (Elastic File System) is a scalable, elastic, and highly available file storage service provided by AWS. The EFS CSI driver allows you to use EFS with Kubernetes. The main advantage of EFS in comparison to EBS is that it can be mounted to multiple pods at the same time (access mode `ReadWriteMany`). This is useful for applications that need to share data between pods.

## Enable installation of EFS CSI driver

On module **TakedaEKSClusterResources**, located in [main.tf](main.tf) file, set the variable`enable_efs_csi_driver = true` to enable installation of EFS CSI driver. This feature is disabled by default, so you need to turn it on explicitly if you want to mount EFS volumes to your kubernetes workload. This will install EFS CSI driver to the EKS cluster and storageclass `cvs-efs` will be created.

## IAM Role Naming

The EFS CSI driver creates an IAM role following cvs Enterprise Cloud naming conventions:

**Format**: `{environment_id}-{apms_id}-efs-csi-driver-role`

**Examples**: 
- Environment: `dev`, APMS ID: `12345` → Role: `dev-12345-efs-csi-driver-role`
- Environment: `tst`, APMS ID: `54321` → Role: `tst-54321-efs-csi-driver-role`
- Environment: `prd`, APMS ID: `12345` → Role: `prd-12345-efs-csi-driver-role`

The `environment_id` and `apms_id` are automatically extracted from your `shared_tags` configuration via the `shared-tags.tf` validator module. You don't need to explicitly pass these variables - they are extracted automatically:

- `environment_id` is extracted from `shared_tags["environment-id"]` (e.g., `"dev"` → `"dev"`)
- `apms_id` is extracted from `shared_tags["apms-id"]` (e.g., `"APMS-12345"` → `"12345"`)

Ensure your `shared_tags` include:
- `"apms-id"` (e.g., `"APMS-12345"`)
- `"environment-id"` (e.g., `"dev"`, `"test"`, `"prod"`)

**Reference**: [AWS Services Naming Conventions 4.36 - IAM Roles](https://cvs.atlassian.net/wiki/spaces/CCE/pages/3765075976/AWS+Services+Naming+Conventions#4.36-IAM-Roles)

## Creation of EFS volume

If you want to create dedicated EFS volume for your EKS cluster, [cvs building block for EFS](https://github.com/cvs/terraform-aws-EFS) is recommended. A proper setting of **security groups** is essential for the availability of EFS from the EKS cluster (EFS has to use the same security group as the EKS worker nodes). Mind the required format of the provided SGs according to the building block [documentation](https://github.com/cvs/terraform-aws-EFS/blob/v1.1.0/variables.tf#L51-L59) (example of the correct format is provided in the `efs.tf` file).

## Provisioning of storage-related resources in kubernetes

Based on the [official example](https://github.com/kubernetes-sigs/aws-efs-csi-driver/blob/v2.1.6/examples/kubernetes/static_provisioning/README.md) for static provisioning, you can find an example created for cvs-specific installation of EFS located at [demo-app/efs](/demo-app/efs) that creates following resources:

- `claim.yaml` - PersistentVolumeClaim (PVC)
  - namespace-specific resource - `backend` namespace is used
    - `ReadWriteMany` access mode
    - uses `cvs-efs` storage class
- `pv.yaml` - PersistentVolume (PV)
  - cluster-wide resource - elevated permissions are required (it's not permitted to create this type of resource running kubectl command from your local machine - you have to use [CICD workflow](https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/demo-app/CICD/CICD.yml) for it)
    - uses `cvs-efs` storage class
    - **EFS id** is required for the creation of PV - it can be linked to the EFS volume created by the cvs building block for EFS (you can also pass the EFS id of an existing EFS volume created manually, the correct format is `fs-xxxxxxxx`)

## Sample application

`pods.yaml` - The sample application consists of two pods (**efs-app-1** and **efs-app-2**):

- pods need to be in the same namespace as the PVC
- the PVC is mounted to the `/data` directory in the pods
- both pods are using the same EFS volume - the data is shared between the pods
