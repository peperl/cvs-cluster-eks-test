# How To: Set Up a GitHub Actions CI/CD Pipeline

Deploy to your EKS cluster from GitHub Actions using OIDC — no stored AWS credentials.

**Prerequisite**: Cluster access working ([setup-cluster-access.md](setup-cluster-access.md))

---

## Overview

Application teams are expected to manage all Kubernetes application deployments via CI/CD. Benefits:

- Manifests are treated as IaC under version control
- Deployments are transparent and auditable
- Rollbacks and roll-forwards are repeatable

The cluster API endpoint is **private** — GitHub Actions workflows must run on a [self-hosted runner](https://example.com/sites/DevOps/SitePages/GitHub-Shared-Self-Hosted-Runners.aspx) with network access to the cluster.

## OIDC IAM Roles — Which Approach to Use

There are two ways to set up GitHub Actions OIDC authentication for EKS workloads. Choose based on what the workflow needs to do:

| | `app_repositories` in EKSClusterResources | [terraform-aws-GitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern) |
|---|---|---|
| **What it creates** | Pre-configured EKS deployment role (`<CLUSTER_NAME>-GitHub-CD`) | IAM role with your own policy |
| **IAM policy** | Pre-baked for EKS kubectl access | You define it — any AWS permissions |
| **Use when** | Deploying manifests to EKS | Deploying infrastructure, accessing S3/RDS, cross-account, custom permissions |
| **Setup** | Add repo name to `app_repositories` list | Separate Terraform workspace |
| **Fine-grained subject** | Trusts all refs in the repo (`repo:cvs/myRepo:*`) | Configurable — lock to branch, tag, or environment |

Both can be used together: use `app_repositories` for the EKS deployment role and GitHubActionsIntegrationPattern for any additional AWS permissions the workflow needs.

### Using GitHubActionsIntegrationPattern alongside this module

If your CI/CD workflow needs permissions beyond EKS access — for example, reading from S3, publishing to ECR, or assuming a cross-account role — provision a separate role using the [terraform-aws-GitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern) building block with a policy scoped to those resources:

```hcl
module "github_actions" {
  source  = "app.terraform.io/cvs/GitHubActionsIntegrationPattern/aws"
  version = "~> 1.0"

  github_repository = "cvs/myapp-iac"  # must be in cvs org
  purpose           = "DEPLOY"               # 2–16 uppercase letters

  # Scope the policy to exactly what the workflow needs
  role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:PutObject"]
      Resource = "arn:aws:s3:::myapp-artifacts/*"
    }]
  })

  shared_tags = local.shared_tags
}
```

The role ARN is available as `module.github_actions.iam_role.iam_role_arn`. Reference it in your workflow alongside the EKS deployment role.

> `create_oidc_provider` defaults to `false` — the GitHub OIDC provider is a foundational account resource provisioned by the AVM. Do not set it to `true` unless you are certain the provider does not already exist in the account.

---

## Prerequisites

1. **GitHub repository** for your Kubernetes manifests — create one at [devops-repo-automation](https://github.com/cvs/devops-repo-automation/issues/new?assignees=&labels=&projects=&template=a2-repo-create-request-form.yml&title=%5BGitHub+Repository+Creation+Request%5D%3A+)
2. **Self-hosted runner access** — request via [GitHub Shared Self-Hosted Runners](https://example.com/sites/DevOps/SitePages/GitHub-Shared-Self-Hosted-Runners.aspx#how-do-i-get-access-to-sshrs) for your repository
3. **JFrog Artifactory repository** for container images — request at [devops-repo-automation](https://github.com/cvs/devops-repo-automation/issues/new?assignees=&labels=&projects=&template=c1-jfrog-repo-create-form.yml&title=%5BJFrog+Repository+Creation+Request%5D%3A+)
4. **OIDC IAM role** — set `app_repositories` in your EKSClusterResources module to your repo name; the IAM role is created automatically

> If your repository was not known at the time the cluster was provisioned, re-apply your EKSClusterResources workspace after adding the repo name to `app_repositories`.

## Container Image Registry — JFrog or ECR?

cvs's standard artifact repository is **JFrog Artifactory**. The existing workflow examples below use JFrog, which works for all EKS clusters via `imagePullSecrets`.

**AWS ECR is also permitted** for EKS workloads — it is explicitly listed as a supported consumer in the [cvs ECR Service Standard (TPMS-00218)](https://cvs.atlassian.net/wiki/spaces/CCE/pages/6858604587/AWS+Elastic+Container+Registry+ECR). The intent is not to replace JFrog, but to allow ECR where it simplifies operations.

| | JFrog Artifactory | AWS ECR |
|---|---|---|
| **cvs standard** | ✅ Primary artifact registry | ✅ Permitted for AWS-native services |
| **EKS pull auth** | `imagePullSecrets` in every pod spec | Automatic via node IAM role — no secrets needed |
| **Image scanning** | JFrog built-in scanning | ⚠️ ECR scanning **must not be used** — use JFrog scanning instead |
| **Repositories** | Managed by DevSecOps team | Self-service via [terraform-aws-ElasticContainerRegistry](https://github.com/cvs/terraform-aws-ElasticContainerRegistry) |
| **Cross-service** | Any consumer | EKS, App Runner, Lambda, S3 only |
| **When to prefer** | Multi-platform, non-AWS consumers | EKS-only workloads where you want to avoid managing pull secrets |

> **Scanning obligation**: Regardless of which registry you use, all container images must be scanned using JFrog's built-in scanning before deployment. ECR's native image scanning must not be used.

### Using ECR with EKS

Provision a private ECR repository using the [terraform-aws-ElasticContainerRegistry](https://github.com/cvs/terraform-aws-ElasticContainerRegistry) building block:

```hcl
module "ecr" {
  source  = "app.terraform.io/cvs/ElasticContainerRegistry/aws"
  version = "~> 1.0"

  repository_index = "001"
  # repository_name auto-generated: <REGION_CODE>-ECR-<APMS_ID>-<app-name>-<ENV><INDEX>
  # e.g. USVGA-ECR-12345-myapp-P001

  # KMS encryption (recommended for production)
  encryption_type = "KMS"
  kms_key_arn     = "arn:aws:kms:us-east-1:123456789012:key/..."

  shared_tags = local.shared_tags
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
  # e.g. 123456789012.dkr.ecr.us-east-1.amazonaws.com/USVGA-ECR-12345-myapp-P001
}
```

Node groups already have ECR pull permissions via the node IAM role — no `imagePullSecrets` are required in pod specs. To push from GitHub Actions, add ECR write permissions to your OIDC role using [terraform-aws-GitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern):

```hcl
module "github_actions_ecr" {
  source  = "app.terraform.io/cvs/GitHubActionsIntegrationPattern/aws"
  version = "~> 1.0"

  github_repository = "cvs/myapp"
  purpose           = "PUBLISH"

  role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ecr:GetAuthorizationToken",
        "ecr:BatchCheckLayerAvailability",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:PutImage"
      ]
      Resource = module.ecr.arn
    },
    {
      Effect   = "Allow"
      Action   = ["ecr:GetAuthorizationToken"]
      Resource = "*"   # GetAuthorizationToken is account-level, not resource-level
    }]
  })

  shared_tags = local.shared_tags
}
```

In the GitHub Actions workflow, replace JFrog authentication with ECR:

```yaml
      - name: Log in to ECR
        run: |
          aws ecr get-login-password --region ${{ env.AWS_REGION }} | \
            docker login --username AWS --password-stdin \
            ${{ env.AWS_ACCOUNT_ID }}.dkr.ecr.${{ env.AWS_REGION }}.amazonaws.com

      - name: Build and push image
        run: |
          docker build -t ${{ env.ECR_REPO_URL }}:${{ env.IMAGE_TAG }} .
          docker push ${{ env.ECR_REPO_URL }}:${{ env.IMAGE_TAG }}
```

Pod specs referencing ECR images require no `imagePullSecrets`:

```yaml
containers:
  - name: myapp
    image: 123456789012.dkr.ecr.us-east-1.amazonaws.com/USVGA-ECR-12345-myapp-P001:1.0.1
    # no imagePullSecrets needed — node IAM role has ECR pull permission
```

---

## Example: kubectl Deployment Workflow

> Use GitHub [variables](https://docs.github.com/en/actions/learn-github-actions/variables) and [secrets](https://docs.github.com/en/actions/security-guides/using-secrets-in-github-actions) rather than hardcoding values in the workflow file.

```yaml
# .github/workflows/deploy.yml
---
name: Deploy to EKS

on:
  push:
    branches: [main]

env:
  CLUSTER_NAME:  USVGA93400-EKS-P001
  K8S_VERSION:   "1.35"           # must match your EKS cluster version
  K8S_NAMESPACE: app
  AWS_ACCOUNT_ID: "990136961234"
  AWS_REGION:    us-east-1
  IMAGE_NAME:    myapp
  IMAGE_TAG:     "1.0.1"
  JFROG_SERVER:  takedaawsuseast-myrepo-docker-local.jfrog.io

jobs:
  deploy:
    runs-on: ["self-hosted", "aws-rhel8"]
    permissions:
      contents:  read      # required for actions/checkout
      id-token:  write     # required to request the OIDC JWT ID token

    steps:
      - uses: actions/checkout@v4

      - name: Ensure PATH is set up correctly
        run: echo "/usr/local/bin" >> $GITHUB_PATH

      # Authenticate to AWS using OIDC — no long-lived credentials stored anywhere.
      # The role ARN follows the pattern: <CLUSTER_NAME>-GitHub-CD
      # It is created automatically when app_repositories is set in EKSClusterResources.
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v3
        with:
          role-to-assume: arn:aws:iam::${{ env.AWS_ACCOUNT_ID }}:role/${{ env.CLUSTER_NAME }}-GitHub-CD
          role-session-name: GHACTIONS-DEPLOY-${{ env.AWS_ACCOUNT_ID }}
          aws-region: ${{ env.AWS_REGION }}

      - name: Generate kubeconfig
        run: aws eks update-kubeconfig --name ${{ env.CLUSTER_NAME }} --region ${{ env.AWS_REGION }}

      # Install kubectl matching the cluster version.
      # https://docs.aws.amazon.com/eks/latest/userguide/install-kubectl.html
      - name: Install kubectl
        uses: azure/setup-kubectl@v3
        with:
          version: v${{ env.K8S_VERSION }}

      - name: Verify cluster connectivity
        run: kubectl get pods -o wide -A

      - name: Switch to application namespace
        run: kubectl config set-context --current --namespace=${{ env.K8S_NAMESPACE }}

      # Create/refresh the imagePullSecret for JFrog Artifactory.
      # JFrog credentials (JFROG_USER, JFROG_PASS) are provisioned automatically
      # into the GitHub org when a JFrog repository is requested — no action needed.
      - name: Refresh JFrog imagePullSecret
        run: |
          kubectl create secret docker-registry privatecred \
            --docker-server=${{ env.JFROG_SERVER }} \
            --docker-username=${{ vars.EKS_DOCS_JFROG_USER }} \
            --docker-password=${{ secrets.MYAPP_JFROG_TOKEN }} \
            --docker-email=johndoe@cvs.com \
            --save-config -o yaml --dry-run=client | kubectl apply -f -

      # Substitute environment-specific values into manifests before applying.
      - name: Render manifests
        run: sed -i.bak 's|APP_IMAGE|${{ env.JFROG_SERVER }}/${{ env.IMAGE_NAME }}:${{ env.IMAGE_TAG }}|' manifests/*.yaml

      - name: Deploy to EKS
        run: kubectl apply --recursive -f manifests/
```

### Pod Manifest — imagePullSecrets

To pull images from JFrog, add `imagePullSecrets` to your Pod or Deployment spec:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: myapp
  namespace: app
spec:
  imagePullSecrets:
    - name: privatecred   # matches the secret name created above
  containers:
    - name: myapp
      image: takedaawsuseast-myrepo-docker-local.jfrog.io/myapp:1.0.1
```

## Example: Helm Deployment

Replace the `kubectl apply` step with:

```yaml
      - name: Generate kubeconfig for Helm
        run: |
          aws eks update-kubeconfig --name ${{ env.CLUSTER_NAME }} --region ${{ env.AWS_REGION }} --kubeconfig ./kubeconfig
          echo "KUBE_CONFIG_DATA=$(cat ~/.kube/config | base64)" >> $GITHUB_ENV

      - name: Helm deploy
        uses: koslib/helm-eks-action@master
        env:
          KUBE_CONFIG_DATA: ${{ env.KUBE_CONFIG_DATA }}
        with:
          exec: >
            helm upgrade myapp ./chart
            --install --wait
            --set image.repository="${{ env.JFROG_SERVER }}/${{ env.IMAGE_NAME }}"
            --set image.tag=${{ env.IMAGE_TAG }}
            --values=./config/values.yaml
            -n ${{ env.K8S_NAMESPACE }}
```

---

## References

- [Known Error Database (KEDB)](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
  - [Wiz Kubernetes connector deleted error](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/terraform-aws/terraform-wiz-kubernetes-connector-deleted-error.md)
  - [JFrog authentication failures](https://github.com/cvs/terraform-cvs-KEDB/blob/main/kedb/devops-automation/jfrog-auth-failures.md)
- [terraform-aws-ElasticContainerRegistry](https://github.com/cvs/terraform-aws-ElasticContainerRegistry) — provision private ECR repositories
- [cvs ECR Service Standard (TPMS-00218)](https://cvs.atlassian.net/wiki/spaces/CCE/pages/6858604587/AWS+Elastic+Container+Registry+ECR)
- [cvs ECR User Guide](https://cvs.atlassian.net/wiki/spaces/CCE/pages/7066780223/AWS+Elastic+Container+Registry+ECR+User+Guide)
- [AWS ECR documentation](https://docs.aws.amazon.com/ecr/)
- [terraform-aws-GitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-GitHubActionsIntegrationPattern) — general-purpose OIDC role with custom IAM policy
- [demo-app/CICD/CICD.yml](../demo-app/CICD/CICD.yml) — reference GitHub Actions workflow for EKS deployment
- [GitHub Actions OIDC hardening](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect)
- [DevOps@cvs: GitHub User Access Guide](https://example.com/sites/DevOps/SitePages/GitHub-User-Access-Guide.aspx)
- [DevOps@cvs: Shared Self-Hosted Runners](https://example.com/sites/DevOps/SitePages/GitHub-Shared-Self-Hosted-Runners.aspx)
- [DevOps@cvs: Authenticating to AWS from GitHub Actions using OIDC](https://example.com/sites/DevOps/SitePages/Authenticating-to-AWS-from-Github-Actions-using-OIDC.aspx)
- [DevOps@cvs: JFrog Artifactory Guide](https://example.com/sites/DevOps/SitePages/JFrog-Artifactory-Guide.aspx)
- [AWS EKS: Create kubeconfig](https://docs.aws.amazon.com/eks/latest/userguide/create-kubeconfig.html)
- [Demo app manifests](../demo-app/manifest/) — working examples of Deployment, Service, Ingress
- [ALB Ingress Controller annotations](https://kubernetes-sigs.github.io/aws-load-balancer-controller/v2.2/guide/ingress/annotations/)
