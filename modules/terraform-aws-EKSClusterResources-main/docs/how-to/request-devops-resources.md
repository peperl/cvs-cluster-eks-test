# How-To: Request DevOps Resources for Your EKS Application

## Overview

This guide walks through the self-service process for requesting the DevOps resources required for deploying applications to cvs EKS clusters, including GitHub repositories and JFrog Artifactory repositories.

## Resources You'll Need

For a complete EKS application deployment, you typically need:

1. **GitHub Repository**: Stores Infrastructure as Code (Kubernetes manifests, Helm charts, CI/CD workflows)
2. **JFrog Artifactory Repository**: Stores container images, Helm charts, and binary artifacts
3. **GitHub Self-Hosted Runner Access**: Enables CI/CD workflows to deploy to AWS/EKS
4. **EKS Cluster Integration**: IAM role for GitHub Actions OIDC authentication

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│  DevOps Self-Service Workflow                               │
│                                                              │
│  1. Request GitHub Repo                                     │
│     └─> devops-repo-automation                             │
│                                                              │
│  2. Request JFrog Repo                                     │
│     └─> devops-repo-automation                             │
│     └─> Auto-creates GitHub org variables/secrets         │
│                                                              │
│  3. Request Runner Access                                  │
│     └─> SharePoint form                                    │
│                                                              │
│  4. Configure EKS Integration                              │
│     └─> Terraform: app_repository parameter                │
│     └─> Creates OIDC IAM role for GitHub                  │
└─────────────────────────────────────────────────────────────┘
```

## Step 1: Request GitHub Repository

### Navigate to Repository Automation

Go to the [devops-repo-automation repository](https://github.com/cvs/devops-repo-automation) on GitHub.

### Create GitHub Repository Request

1. Click **Issues** tab
2. Click **New Issue**
3. Select **"GitHub Repository Creation Request"** template
4. Or use direct link: [GitHub Repository Creation Request](https://github.com/cvs/devops-repo-automation/issues/new?assignees=&labels=&projects=&template=a2-repo-create-request-form.yml&title=%5BGitHub+Repository+Creation+Request%5D%3A+)

### Fill Out the Request Form

**Required Information**:

- **Repository Name**: `my-eks-application`
  - Use kebab-case (lowercase with hyphens)
  - Should be descriptive of your application

- **Repository Description**: Short description of the application purpose
  - Example: "Kubernetes manifests and CI/CD workflows for the Customer Portal application"

- **Visibility**:
  - `Internal` (recommended) - Visible to all cvs GitHub org members
  - `Private` - Visible only to specific teams

- **Initialize Repository**:
  - ✓ Add README.md
  - ✓ Add .gitignore (select: Terraform or Python based on your needs)
  - ✓ Add LICENSE (typically: None or MIT)

- **Team Access**:
  - Specify which GitHub teams need access
  - Provide access levels: `read`, `write`, or `admin`

- **Additional Features**:
  - ✓ Enable Issues
  - ✓ Enable Projects
  - ✓ Enable Actions (required for CI/CD)

### Submit and Wait for Approval

1. Click **Submit new issue**
2. The DevSecOps team will review (typically 1-2 business days)
3. You'll receive a notification when the repository is created
4. Repository URL will be: `https://github.com/cvs/my-eks-application`

## Step 2: Request JFrog Artifactory Repository

### Navigate to Repository Automation

Go to the same [devops-repo-automation repository](https://github.com/cvs/devops-repo-automation).

### Create JFrog Repository Request

1. Click **Issues** tab
2. Click **New Issue**
3. Select **"JFrog Repository Creation Request"** template
4. Or use direct link: [JFrog Repository Creation Request](https://github.com/cvs/devops-repo-automation/issues/new?assignees=&labels=&projects=&template=c1-jfrog-repo-create-form.yml&title=%5BJFrog+Repository+Creation+Request%5D%3A+)

### Fill Out the Request Form

**Required Information**:

- **Repository Name**: `my-app-docker-local`
  - Use descriptive naming
  - Suffix with repository type: `-docker-local`, `-helm-local`, `-generic-local`

- **Repository Type**: Select from:
  - `Docker` - For container images (most common for EKS)
  - `Helm` - For Helm charts
  - `Generic` - For binary artifacts, tarballs, etc.
  - `Maven`, `NPM`, `PyPI` - Language-specific package types

- **Package Type**:
  - For Docker: Select `Docker`
  - For Helm: Select `Helm`

- **Repository Description**: Brief description
  - Example: "Docker images for Customer Portal microservices"

- **Team/Group Access**:
  - Specify Okta groups that need access
  - Permissions: `read`, `write`, `deploy`, `admin`

- **Integration Requirements**:
  - ✓ GitHub Actions integration (creates org-level variables)
  - GitHub Repository: `cvs/my-eks-application`
  - Specify which repositories need pull access

### Automatic GitHub Integration

When you request GitHub Actions integration, the DevSecOps team automatically creates:

**GitHub Organization Variables** (visible in repo Settings > Secrets and variables > Actions):
- `MYAPP_JFROG_USER`: Service account username for JFrog authentication
- Variable name format: `<APP_NAME>_JFROG_USER`

**GitHub Organization Secrets**:
- `MYAPP_JFROG_TOKEN`: Authentication token for JFrog API/registry access
- Secret name format: `<APP_NAME>_JFROG_TOKEN`

**Important**: Note the exact variable names provided in the issue response, as you'll need them in your GitHub Actions workflows.

### Submit and Wait for Approval

1. Click **Submit new issue**
2. DevSecOps team reviews and provisions (typically 1-2 business days)
3. You'll receive:
   - JFrog repository URL
   - GitHub variable/secret names
   - Access instructions

**Example JFrog Repository URL**:
```
takedaawsuseast-myapp-docker-local.jfrog.io
```

## Step 3: Request GitHub Self-Hosted Runner Access

### Why Self-Hosted Runners?

cvs's GitHub self-hosted runners have:
- Access to cvs internal networks (required for EKS private endpoints)
- Pre-installed tools (kubectl, AWS CLI, Terraform)
- Connectivity to AWS accounts via network paths

### Request Access

1. Navigate to [GitHub Shared Self-Hosted Runners Guide](https://example.com/sites/DevOps/SitePages/GitHub-Shared-Self-Hosted-Runners.aspx)
2. Click **"How do I get access to SSHRs"** section
3. Fill out the access request form (linked in the document)

**Required Information**:
- GitHub username
- Repository name (from Step 1)
- Business justification
- Runner labels needed:
  - `self-hosted` (always required)
  - `aws-rhel8` (for AWS/EKS deployments)
  - `terraform` (if using Terraform in CI/CD)

### Verify Access

Once approved, test access by creating a simple workflow:

**.github/workflows/test-runner.yml**:
```yaml
name: Test Self-Hosted Runner Access

on: workflow_dispatch

jobs:
  test:
    runs-on: ["self-hosted", "aws-rhel8"]
    steps:
      - name: Test Runner Access
        run: |
          echo "Runner access confirmed"
          which kubectl
          which aws
          aws --version
```

Run the workflow manually and verify it completes successfully.

## Step 4: Integrate GitHub Repository with EKS Cluster

### Why This Integration is Needed

The EKS cluster needs to trust your GitHub repository to allow GitHub Actions to deploy applications. This is done via OIDC (OpenID Connect) authentication, which creates an IAM role that GitHub Actions can assume.

### For Mode 1 Teams (CSE-Managed Clusters)

If your cluster is managed by Cloud Solutions Engineering (CSE):

1. **Raise Cloud Support Request**: Go to [Cloud Requests Portal](http://cvs.info/CloudRequests)
2. Select **"EKS Support"** category
3. Provide:
   - EKS Cluster Name (e.g., `USVGA12345-EKS-P001`)
   - GitHub Repository URL from Step 1
   - Request: "Integrate GitHub repository with EKS for CI/CD deployments"

The CSE team will update the EKS cluster configuration to add the OIDC trust relationship.

### For Mode 2 Teams (Self-Managed Clusters)

If you manage your own EKS cluster via Terraform:

1. **Update terraform-aws-EKSClusterResources Module**

Edit your `eks-cluster-resources/main.tf`:

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "3.5.0"

  # ... other configuration ...

  # Add GitHub repository integration
  app_repository = "cvs/my-eks-application"

  # ... other configuration ...
}
```

2. **Apply Terraform Changes**

```bash
cd iac/eks/eks-cluster-resources
terraform plan
terraform apply
```

3. **Verify IAM Role Creation**

```bash
aws iam get-role --role-name USVGA12345-EKS-P001-GitHub-CD
```

The role name format is: `<CLUSTER_NAME>-GitHub-CD`

## Step 5: Verify Complete Integration

### Check GitHub Variables/Secrets

1. Go to your GitHub repository
2. Navigate to **Settings** > **Secrets and variables** > **Actions**
3. Under **Variables** tab, verify:
   - `MYAPP_JFROG_USER` exists (value: service account name)
4. Under **Secrets** tab, verify:
   - `MYAPP_JFROG_TOKEN` exists (value: hidden)

### Test JFrog Access

```bash
# Login to JFrog from command line
docker login takedaawsuseast-myapp-docker-local.jfrog.io \
  --username <JFROG_USER> \
  --password <JFROG_TOKEN>

# Pull test image (if any exist)
docker pull takedaawsuseast-myapp-docker-local.jfrog.io/test:latest
```

### Test GitHub Actions OIDC

Create a test workflow to verify OIDC authentication works:

**.github/workflows/test-oidc.yml**:
```yaml
name: Test OIDC Authentication

on: workflow_dispatch

env:
  CLUSTER_NAME: USVGA12345-EKS-P001
  AWS_ACCOUNT_ID: 123456789012
  AWS_REGION: us-east-1

jobs:
  test-oidc:
    runs-on: ["self-hosted", "aws-rhel8"]
    permissions:
      contents: read
      id-token: write  # Required for OIDC

    steps:
      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v3
        with:
          role-to-assume: arn:aws:iam::${{ env.AWS_ACCOUNT_ID }}:role/${{ env.CLUSTER_NAME }}-GitHub-CD
          role-session-name: test-oidc-session
          aws-region: ${{ env.AWS_REGION }}

      - name: Verify AWS Identity
        run: |
          aws sts get-caller-identity

      - name: Verify EKS Access
        run: |
          aws eks describe-cluster --name ${{ env.CLUSTER_NAME }}
```

Run the workflow and verify all steps complete successfully.

## Complete Example Checklist

Use this checklist to track your DevOps resource requests:

- [ ] GitHub repository created via devops-repo-automation
- [ ] JFrog Artifactory repository created via devops-repo-automation
- [ ] GitHub org variables/secrets automatically provisioned for JFrog
- [ ] Self-hosted runner access granted
- [ ] Test workflow runs successfully on self-hosted runner
- [ ] EKS cluster integrated with GitHub repository (Mode 1: via Cloud Request, Mode 2: via Terraform)
- [ ] IAM role exists: `<CLUSTER_NAME>-GitHub-CD`
- [ ] OIDC test workflow authenticates successfully to AWS
- [ ] kubectl can list EKS resources via GitHub Actions

## Timeline Expectations

| Step | Typical Turnaround | Notes |
|------|-------------------|-------|
| GitHub Repo Request | 1-2 business days | Faster for straightforward requests |
| JFrog Repo Request | 1-2 business days | Includes GitHub variable setup |
| Self-Hosted Runner Access | 1 business day | Usually same-day if requested early |
| EKS Integration (Mode 1) | 2-3 business days | Requires CSE team coordination |
| EKS Integration (Mode 2) | Immediate | Self-service via Terraform apply |

**Pro Tip**: Submit all requests (GitHub, JFrog, Runner access) simultaneously to parallelize the approval process.

## Common Issues and Solutions

### Issue: JFrog variables not appearing in GitHub

**Cause**: Variables created at organization level, not repository level

**Solution**:
1. Check Settings > Secrets and variables > Actions
2. Look under both "Repository" and "Environment" tabs
3. Org-level variables should be available to all repos in the organization

### Issue: GitHub Actions can't assume IAM role

**Cause**: Trust relationship not configured or repository name mismatch

**Solution**:
```bash
# Verify trust policy in IAM role
aws iam get-role --role-name USVGA12345-EKS-P001-GitHub-CD \
  --query 'Role.AssumeRolePolicyDocument'

# Check the Condition statement includes correct repository
# Example: "repo:cvs/my-eks-application:*"
```

### Issue: Self-hosted runner not picking up jobs

**Cause**: Runner labels don't match job requirements or runner offline

**Solution**:
1. Check runner status in GitHub repo Settings > Actions > Runners
2. Verify your workflow uses correct labels: `["self-hosted", "aws-rhel8"]`
3. Contact DevSecOps if runner appears offline

## Next Steps

Once all resources are provisioned:

1. [How-To: Set Up GitHub Actions CI/CD Pipeline](./cicd-github-actions.md) - Configure your complete deployment workflow
2. [How-To: Deploy Your First Application](./deploy-first-application.md) - Deploy to EKS

## Related Documentation

- [DevOps@cvs: GitHub User Access Guide](https://example.com/sites/DevOps/SitePages/GitHub-User-Access-Guide.aspx)
- [DevOps@cvs: JFrog Artifactory Guide](https://example.com/sites/DevOps/SitePages/JFrog-Artifactory-Guide.aspx)
- [DevOps@cvs: GitHub Actions Starter Workflows](https://example.com/sites/DevOps/SitePages/GitHub-Actions-Starter-Workflows.aspx)
- [DevOps@cvs: Container Deployment Best Practices](https://example.com/sites/DevOps/SitePages/Container-deployment.aspx)
- [terraform-aws-TakedaGitHubActionsIntegrationPattern](https://github.com/cvs/terraform-aws-TakedaGitHubActionsIntegrationPattern)

## Support Contacts

**For GitHub and JFrog Issues**:
- [DevSecOps Intake Form](https://cvs.info/DevOpsSupport)
- AskIT: Search for "DevOps Support"

**For EKS and AWS Issues**:
- Mode 1: [Cloud Requests Portal](http://cvs.info/CloudRequests)
- Mode 2: AIDE Architecture consultation via email

**For Self-Hosted Runner Issues**:
- Check [GitHub Shared Self-Hosted Runners Guide](https://example.com/sites/DevOps/SitePages/GitHub-Shared-Self-Hosted-Runners.aspx)
- Contact DevSecOps via intake form
