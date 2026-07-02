# How To: Access AWS Resources from Pods Using IRSA

Grant Kubernetes pods IAM permissions to call AWS APIs (S3, DynamoDB, Secrets Manager, etc.) without storing credentials.

**Prerequisite**: Cluster access working ([setup-cluster-access.md](setup-cluster-access.md))

---

## What Is IRSA?

IAM Roles for Service Accounts (IRSA) lets pods assume an AWS IAM role via a Kubernetes service account annotation, using the cluster's OIDC provider as the trust bridge. No credentials are stored in pods or Kubernetes secrets.

See [AWS IRSA documentation](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html) for the full mechanism.

## Prerequisites

- An IAM role with the permissions your pods need, with a trust policy scoped to your cluster's OIDC provider
- The `oidc_provider_arn` output from your control plane workspace (available via `terraform output` or Terraform Cloud)

Contact the cvs Cloud team or your Solutions Architect to have the IAM role created with the correct trust policy.

## Step 1: Annotate the Service Account

```bash
# Set your namespace
kubectl config set-context --current --namespace=app

# Write the patch file
cat > /tmp/patch-sa.yaml << 'EOF'
metadata:
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::148761683065:role/DEV-12345-EKSBE-ROLE
    eks.amazonaws.com/sts-regional-endpoints: "true"
EOF

# Patch the default service account
# All pods that don't specify a serviceAccountName use `default`
kubectl patch serviceaccount default --patch-file /tmp/patch-sa.yaml

# Verify
kubectl get serviceaccount default -o yaml
```

> For microservices that need different IAM permissions, create separate service accounts per workload and annotate each one with the appropriate role ARN. See [Kubernetes Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/).

## Step 2: Verify AWS Access from a Pod

```bash
# Spin up a temporary pod with the AWS CLI
kubectl run aws-cli --image=amazon/aws-cli --command -- sleep 9999

# Open a shell in the pod
kubectl exec -it aws-cli -- sh

# Inside the pod — confirm the role was assumed correctly
env | grep AWS
# AWS_ROLE_ARN=arn:aws:iam::148761683065:role/DEV-12345-EKSBE-ROLE
# AWS_WEB_IDENTITY_TOKEN_FILE=/var/run/secrets/eks.amazonaws.com/serviceaccount/token
# AWS_DEFAULT_REGION=us-east-1

aws sts get-caller-identity
# {
#   "Arn": "arn:aws:sts::148761683065:assumed-role/DEV-12345-EKSBE-ROLE/botocore-session-..."
# }

# Test actual AWS access (example: S3)
aws s3 ls

exit

# Clean up the test pod
kubectl delete pod aws-cli --cascade=foreground
```

## Step 3: Deploy Your Application

Once the service account annotation is verified, deploy your application. Pods in the namespace automatically inherit the IAM role:

```bash
kubectl apply -f /path/to/my/deployment.yaml
```

---

## References

- [AWS: Assign IAM roles to Kubernetes service accounts](https://docs.aws.amazon.com/eks/latest/userguide/associate-service-account-role.html)
- [AWS: IAM Roles for Service Accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
- [EKS Workshop: IRSA — Deploy Sample Pod](https://archive.eksworkshop.com/beginner/110_irsa/deploy/)
- [Kubernetes: Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/)
- [Known Error Database (KEDB)](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
