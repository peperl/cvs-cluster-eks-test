# How To: Set Up Cluster Access

Configure `kubectl` and the AWS CLI to connect to your EKS cluster.

**Time**: 15–20 minutes  
**Prerequisite**: Both EKS workspaces deployed successfully ([Getting Started](https://github.com/cvs/terraform-aws-EKSCluster/blob/main/docs/tutorials/getting-started.md))

---

## 1. Network Prerequisites

The EKS API endpoint is **private** — it is not reachable from the public internet. You must access it from:

- A cvs laptop with ZPA (ZScaler Private Access) enabled
- An [AWS Workspace](https://example.com/:p:/r/sites/ICContheRoof/_layouts/15/Doc.aspx?sourcedoc=%7BE79A962A-BFCA-4F25-824F-2393B6CA2E1C%7D) (for contractors — network access is included by default)
- A deployment/jump host in a VPC subnet with cluster access

> **Windows / AWS Workspace users**: WSL is strongly recommended. It gives you `sudo` for package installs without requiring temporary admin privileges every time (`wsl --install` from PowerShell, not "Run as Administrator"; then `wsl --update` and `wsl --set-default-version 1` on AWS Workspaces).

## 2. Install the AWS CLI

```bash
# Verify version — must be 2.11+
aws --version
# aws-cli/2.11.17 Python/3.11.3 ...
```

If not installed: [AWS CLI v2 installation guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)

### Configure AWS SSO

Create or edit `~/.aws/config`:

```ini
[sso-session tec-sso]
sso_start_url         = https://d-90677b2a7e.awsapps.com/start#/
sso_region            = us-east-1
sso_registration_scopes = sso:account:access

# sso_account_id: find it under Billing > Account Settings in the AWS console
# sso_role_name:
#   _Developer-Dev      for dev accounts
#   _Developer-TestProd for non-dev accounts
[profile default]
sso_session    = tec-sso
sso_account_id = 451123112332   # replace with your account ID
sso_role_name  = _Developer-Dev
region         = us-east-1
output         = json
```

```bash
# Log in
aws sso login

# Verify
aws sts get-caller-identity
```

## 3. Install kubectl

Install a version that **matches your EKS cluster version** — the Kubernetes version skew policy requires the client to be within one minor version of the server.

```bash
# Find your cluster version
aws eks describe-cluster --name <cluster-name> --region us-east-1 \
  --query 'cluster.version' --output text
```

Install guides:
- [AWS kubectl installation guide](https://docs.aws.amazon.com/eks/latest/userguide/install-kubectl.html) (recommended)
- [kubernetes.io — Install Tools](https://kubernetes.io/docs/tasks/tools/)

Verify:

```bash
kubectl version --client
```

## 4. Generate a kubeconfig

```bash
# List clusters in your account
aws eks list-clusters --region us-east-1

# Update your local kubeconfig
aws eks update-kubeconfig --name USVGA12345-EKS-D001 --region us-east-1
```

The cluster name is available as the `cluster_name` output from your control plane Terraform workspace, or from the `update-kubeconfig` output:

```bash
terraform output update-kubeconfig
# aws eks update-kubeconfig --name USVGA12345-EKS-D001 --region us-east-1
```

## 5. Verify Access

```bash
# Should show the API server URL and CoreDNS
kubectl cluster-info

# All nodes should be Ready
kubectl get nodes

# All system pods should be Running
kubectl get pods -n kube-system -o wide

# List available namespaces (your app namespaces should appear here)
kubectl get ns

# Useful diagnostics
kubectl get --raw '/healthz?verbose'
kubectl api-versions
```

## 6. Switch to Your Application Namespace

The `default` namespace must not be used (CIS and cvs EKS hardening standard). Set your application namespace as the default for your kubectl session:

```bash
kubectl config set-context --current --namespace=app
```

See [Kubernetes Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/) for background.

---

**Next**: [Set up a CI/CD pipeline](cicd-github-actions.md) | [Access AWS resources from pods using IRSA](irsa-aws-access.md)

---

**Stuck?** Search the **[Known Error Database (KEDB)](https://github.com/cvs/terraform-cvs-KEDB)** — a community-maintained catalogue of known errors and resolutions for cvs Terraform modules and EKS.
