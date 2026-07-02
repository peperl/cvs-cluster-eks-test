# S3 CSI driver

This directory demonstrates how to use the [Mountpoint for Amazon S3 Container Storage Interface
(CSI) Driver](https://github.com/awslabs/mountpoint-s3-csi-driver) with an EKS cluster to mount an
S3 bucket as a volume in your Kubernetes pods and creates a file with name as the current date/time.

[Amazon S3 (Simple Storage Service)](https://aws.amazon.com/s3/) is a scalable, high-speed,
web-based cloud storage service designed for online backup and archiving of data and applications on
AWS. The S3 CSI driver allows you to use S3 with Kubernetes. The main advantage of S3 is its
scalability and durability, making it suitable for storing large amounts of data that need to be
accessed by multiple pods.

<!--
In the file `main.tf` you can find an example of how to enable the installation of S3 CSI driver and
in `demo-app/s3` directory how to create a PersistentVolumeClaim (PVC) and a PersistentVolume (PV)
for the S3 bucket those are mounted to the application pods. -->

## Enable installation of S3 CSI driver

On module **TakedaEKSClusterResources**, set the variable `enable_s3_csi_driver = true` to enable
installation of S3 CSI driver. This feature is disabled by default, so you need to turn it on
explicitly if you want to mount S3 bucket to your kubernetes workload. This will install S3 CSI
driver to the EKS cluster.

## Creation of S3 bucket

If you want to create dedicated S3 bucket for your EKS cluster, [cvs building block for
S3](https://github.com/cvs/terraform-aws-S3) is recommended. (example is provided in the
`s3.tf` file).

## Provisioning of storage-related resources in kubernetes

Based on the [official Kubernets static provisioning
example](https://github.com/awslabs/mountpoint-s3-csi-driver/blob/main/examples/kubernetes/static_provisioning/README.md),
you can find an example created for cvs-specific installation of S3 located at
[demo-app/s3](/demo-app/s3) that creates following resources:
- `claim.yaml` - PersistentVolumeClaim (PVC)
    - namespace-specific resource - `default` namespace is used
    - `ReadWriteMany` access mode
- `pv.yaml` - PersistentVolume (PV)
    - mountOptions -> prefix - the prefix to be used for the S3 bucket. This prefix will be used to
    organize the data within the bucket, allowing you to separate different datasets or
    applications.
    - **S3 bucket name** is required for the creation of PV - it can be linked to the S3 bucket
    created by the cvs building block for S3 (you can also pass the S3 bucket name of an existing
    S3 bucket created manually)

## Sample application

`pods.yaml` - The sample application consists of one pod :
- pods need to be in the same namespace as the PVC
- The PVC is mounted to the `/data` directory in the pods

## References

- [AWS S3 CSI Driver Documentation](https://github.com/awslabs/mountpoint-s3-csi-driver)
- [Kubernets static provisioning example](https://github.com/awslabs/mountpoint-s3-csi-driver/tree/main/examples/kubernetes/static_provisioning)
- [Sample 2048 application](../../demo-app/manifest)
