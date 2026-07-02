# Enable Prefix Delegation Example

Enable prefix delegation for improved pod density on Nitro-based EC2 instances.

## Key Settings

```hcl
enable_prefix_delegation = true
# warm_prefix_target = 2  # Optional, defaults to 1
```

## Requirements

- **Nitro instances only**: t3/t3a, t4g, m5+, c5+, r5+, and newer
  - https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-types.html#ec2-nitro-instances
- Sufficient IP space in VPC subnets

## Verify Deployment

```bash
kubectl get ds aws-node -n kube-system -o yaml | grep ENABLE_PREFIX_DELEGATION
```

Should output: `ENABLE_PREFIX_DELEGATION: "true"`
