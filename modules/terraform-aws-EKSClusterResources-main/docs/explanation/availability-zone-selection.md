# Availability Zone Selection for EKS Node Groups

## Overview

The `availability_zone` parameter allows you to specify a target availability zone for EKS node group placement. This feature is useful when you need nodes in a specific AZ for:

- Latency requirements
- Colocation with other AWS resources (e.g., EBS volumes, RDS instances)
- Cost optimization (using cheaper AZs)
- Compliance or regulatory requirements

## Usage

### Basic Example

Place all nodes in a specific availability zone:

```hcl
module "eks-cluster-resources" {
  source  = "app.terraform.io/cvs/EKSClusterResources/aws"
  version = "~> 5.0"

  node_groups_config = {
    "01" = {
      "ami_type"            = "BOTTLEROCKET_x86_64"
      "capacity_type"       = "ON_DEMAND"
      "desired_size"        = 2
      "disk_size"           = 50
      "instance_types"      = ["m5.xlarge"]
      "maximum_size"        = 3
      "minimum_size"        = 2
      "single_az_node_group" = false
      "availability_zone"   = "us-east-1a"  # Place nodes only in us-east-1a
      "labels" = {
        "availability-zone" = "us-east-1a"
        "tier" = "database"
      }
    }
  }

  # ... other configuration ...
}
```

### Combined with single_az_node_group

You can combine `availability_zone` with `single_az_node_group` to place all nodes in the first subnet of the specified AZ (though `availability_zone` alone already filters to a single AZ):

```hcl
node_groups_config = {
  "01" = {
    "ami_type"            = "BOTTLEROCKET_x86_64"
    "capacity_type"       = "ON_DEMAND"
    "desired_size"        = 2
    "disk_size"           = 50
    "instance_types"      = ["m5.xlarge"]
    "maximum_size"        = 3
    "minimum_size"        = 2
    "single_az_node_group" = true          # Use only first subnet from filtered list
    "availability_zone"   = "us-east-1b"   # Filter to us-east-1b first
    "labels" = {
      "availability-zone" = "us-east-1b"
      "tier"             = "database"
    }
  }
}
```

**Note**: Since `availability_zone` already filters subnets to a single AZ, setting `single_az_node_group = true` is redundant but harmless - it will use the first subnet from the already-filtered list.

### Multi-AZ Node Groups

Create different node groups in different AZs for high availability with AZ-specific placement:

```hcl
node_groups_config = {
  "az-a-nodes" = {
    "ami_type"            = "BOTTLEROCKET_x86_64"
    "capacity_type"       = "ON_DEMAND"
    "desired_size"        = 2
    "instance_types"      = ["m5.xlarge"]
    "maximum_size"        = 3
    "minimum_size"        = 2
    "disk_size"           = 50
    "availability_zone"   = "us-east-1a"
    "single_az_node_group" = true
    "labels" = {
      "availability-zone" = "us-east-1a"
      "tier"             = "frontend"
    }
  },
  "az-b-nodes" = {
    "ami_type"            = "BOTTLEROCKET_x86_64"
    "capacity_type"       = "ON_DEMAND"
    "desired_size"        = 2
    "instance_types"      = ["m5.xlarge"]
    "maximum_size"        = 3
    "minimum_size"        = 2
    "disk_size"           = 50
    "single_az_node_group" = true
    "availability_zone"   = "us-east-1b"
    "labels" = {
      "availability-zone" = "us-east-1b"
      "tier"             = "batch"
    }
  }
}
```

## Validation and Error Handling

The module includes comprehensive validation and error handling:

### Format Validation

The `availability_zone` must be in the format `region-az` (e.g., `us-east-1a`, `eu-west-1b`). Invalid formats will be rejected during `terraform plan`:

```
Error: Invalid value for variable

availability_zone must be a valid AWS availability zone format (e.g., 'us-east-1a', 'eu-central-1b').
```

**Valid formats:**
- Pattern: `[a-z]{2}-[a-z]+-[0-9]+[a-z]` (e.g., `us-east-1a`, `eu-west-2c`, `ap-south-1b`)
- Must match AWS availability zone naming conventions

### Availability Zone Validation

The module validates that the specified AZ exists in the current AWS region:

```
Error: Resource precondition failed

Availability zone 'us-east-1d' does not exist in the current AWS region or is not available.
Available AZs: us-east-1a, us-east-1b, us-east-1c
```

### Subnet Existence Check

If you specify an AZ that doesn't exist in your provided subnets, you'll get a clear error:

```
Error: Resource precondition failed

The specified availability_zone 'us-east-1d' does not exist in any of the
provided subnets.
Available availability zones from your subnets: us-east-1a, us-east-1b, us-east-1c.
Please specify one of the available zones or leave availability_zone empty to
use all zones.
```

### Empty Subnet List Prevention

If filtering results in no subnets (e.g., wrong AZ specified), you'll receive:

```
Error: Resource precondition failed

No subnets found in availability zone 'us-east-1e'.
Please ensure subnets exist in the specified AZ or remove the availability_zone parameter.
```

For node groups without any subnets:

```
Error: Resource precondition failed

No subnets found for node group 'my-nodegroup'.
Availability zone 'us-east-1e' was specified, but no subnets exist in this AZ.
Available AZs from your subnets: us-east-1a, us-east-1b, us-east-1c.
Please ensure:
1. The specified availability_zone exists in your AWS region
2. Subnets are configured in the target availability zone
3. The subnet_ids variable contains valid subnet IDs
```

## Important Notes

- **Backward Compatible**: This parameter is optional. If omitted or set to empty string, nodes will be distributed across all available AZs (default behavior)
- **Required Parameters**: When defining node groups, ensure all required parameters are specified:
  - `ami_type` or `ami_id`
  - `capacity_type` (ON_DEMAND or SPOT)
  - `desired_size`, `minimum_size`, `maximum_size`
  - `disk_size`
  - `instance_types`
  - `single_az_node_group`
- **Subnet Requirements**: The specified AZ must have subnets configured in your VPC
- **Validation Timing**: 
  - Format validation happens during `terraform plan` (via variable validation)
  - Regional AZ existence check happens during `terraform plan` (via data source)
  - Subnet existence validation happens during both `terraform plan` and `terraform apply` (via preconditions)
- **Regional Constraint**: The AZ must belong to the same region as your EKS cluster and must be available in that region
- **Single vs Multi-AZ**: Without `availability_zone`, EKS distributes nodes across all available AZs for high availability. Use this parameter when you have specific placement requirements
- **Implementation**: The module internally filters the provided subnet list to only include subnets in the specified AZ, then passes this filtered list to the EKS node group

## How It Works

### Internal Implementation

When you specify an `availability_zone`, the module:

1. **Validates Format**: Checks the AZ follows AWS naming convention (`[a-z]{2}-[a-z]+-[0-9]+[a-z]`)
2. **Queries Available AZs**: Uses `data.aws_availability_zones.available` to get all AZs in the current region
3. **Validates AZ Exists**: Confirms the specified AZ exists in the region and is available
4. **Filters Subnets**: Filters the provided subnet list to only include subnets in the target AZ:
   ```hcl
   effective_subnet_ids = [
     for s in data.aws_subnet.selected :
     s.id
     if s.availability_zone == local.target_az
   ]
   ```
5. **Validates Subnet Count**: Ensures at least one subnet exists after filtering
6. **Creates Node Group**: Passes the filtered subnet IDs to the EKS node group

### Interaction with single_az_node_group

- When `availability_zone` is specified, it filters subnets to that AZ first
- If `single_az_node_group = true` is also set, it takes the **first subnet** from the filtered list
- If `availability_zone` is **not** specified and `single_az_node_group = true`, it uses the first subnet from all available subnets
- If both are omitted, all subnets are used (multi-AZ deployment)

### Validation Resources

The module uses two validation resources:

1. **`null_resource.validate_az_config`**: Validates subnet configuration and AZ availability at the config level
2. **`null_resource.az_validation`**: Performs data-driven validation against actual AWS resources

## Use Cases

### Latency-Sensitive Applications

Place application nodes in the same AZ as your database:

```hcl
node_groups_config = {
  "app-nodes" = {
    "availability_zone" = "us-east-1a"  # Same AZ as RDS instance
    # ... other configuration ...
  }
}
```

### Cost Optimization

Use specific AZs that offer better pricing or capacity:

```hcl
node_groups_config = {
  "cost-optimized" = {
    "capacity_type"     = "SPOT"
    "availability_zone" = "us-east-1c"  # Better SPOT pricing
    # ... other configuration ...
  }
}
```

### Compliance Requirements

Meet regulatory requirements for data residency:

```hcl
node_groups_config = {
  "compliant-nodes" = {
    "availability_zone" = "eu-west-1a"  # Specific AZ for compliance
    # ... other configuration ...
  }
}
```

## Troubleshooting

### Issue: "No subnets found in availability zone"

**Error Message:**
```
No subnets found in availability zone 'us-east-1e'.
Please ensure subnets exist in the specified AZ or remove the availability_zone parameter.
```

**Cause**: The specified AZ doesn't have any subnets in your VPC.

**Solution**:
1. Verify the AZ exists in your region: `aws ec2 describe-availability-zones --region us-east-1`
2. Check your VPC subnets: `aws ec2 describe-subnets --filters "Name=vpc-id,Values=<your-vpc-id>"`
3. Ensure subnets exist in the target AZ
4. Update your VPC configuration to include subnets in the desired AZ

### Issue: "availability_zone does not exist in any of the provided subnets"

**Cause**: You specified an AZ that isn't included in your subnet list.

**Solution**:
1. Review the list of available AZs in the error message
2. Either:
   - Choose one of the available AZs from the list
   - Add subnets in the desired AZ to your VPC configuration
   - Remove the `availability_zone` parameter to use all AZs

### Issue: Format validation error

**Error Message:**
```
availability_zone must be a valid AWS availability zone format (e.g., 'us-east-1a', 'eu-central-1b').
```

**Cause**: The AZ format doesn't match AWS naming convention.

**Solution**: Use the format `region-az` where:
- Region format: `[a-z]{2}-[a-z]+-[0-9]+` (e.g., `us-east-1`, `eu-west-2`)
- AZ suffix: Single lowercase letter (e.g., `a`, `b`, `c`)
- Examples: `us-east-1a`, `eu-central-1b`, `ap-south-1c`
- **Invalid**: `us-east1a` (missing dash), `use1-az1` (wrong format)

### Issue: "Availability zone does not exist in the current AWS region"

**Error Message:**
```
Availability zone 'us-east-1d' does not exist in the current AWS region or is not available.
Available AZs: us-east-1a, us-east-1b, us-east-1c
```

**Cause**: The specified AZ doesn't exist in the current AWS region or is not currently available.

**Solution**:
1. Check the list of available AZs provided in the error message
2. Verify your AWS region is correct
3. Choose an AZ from the available list
4. Note: AZ availability can change - some AZs may be restricted or unavailable

## Migration Guide

### From single_az_node_group Only

If you were using `single_az_node_group = true`:

**Before:**
```hcl
"single_az_node_group" = true  # Uses first subnet's AZ
```

**After (to specify the AZ):**
```hcl
"single_az_node_group" = true
"availability_zone"    = "us-east-1a"  # Now explicit control
```

### From Default Multi-AZ

No changes needed - the parameter is backward compatible. Your existing configurations will continue to work.

## Security Considerations

**Important**: While this feature doesn't change security posture, consider:

1. **High Availability**: Single-AZ deployments reduce availability during AZ outages
2. **Approval Required**: Custom node configurations may require cvs Security approval
3. **Audit Trail**: Document the reason for AZ-specific placement in your IaC comments

## See Also

- Main [README.md](../README.md) for module documentation
- [Complete AZ Selection Example](../examples/az-selection/) - Full working example with three node groups
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [AWS Availability Zones](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/using-regions-availability-zones.html)
