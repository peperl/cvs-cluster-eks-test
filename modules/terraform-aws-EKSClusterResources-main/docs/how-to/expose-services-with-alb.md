# How-To: Expose Services with ALB, ACM Certificates, and DNS

## Overview

This guide demonstrates how to expose your Kubernetes services to the cvs network (internal) or the internet (external) using AWS Application Load Balancers (ALBs), TLS/SSL certificates from AWS Certificate Manager (ACM), and automated DNS configuration via external-dns.

## Service Exposure Options in cvs

### Internal Services (Most Common)

Services accessible only from cvs corporate networks:
- **Use Case**: Internal tools, APIs, admin portals
- **ALB Scheme**: `internal`
- **Network**: ALB placed in private subnets, accessible via ZPA/VPN
- **DNS Zones**: `.ent.cvs.com`, `.com.cvs.com`, `.man.cvs.com`, `.pdt.cvs.com`, `.rnd.cvs.com`

### External Services (Special Approval Required)

Services accessible from the internet:
- **Use Case**: Customer-facing applications, public APIs
- **ALB Scheme**: `internet-facing`
- **Network**: ALB placed in public subnets with internet gateway
- **Security**: NLB in `tec-sec-sec-prd` account, Palo Alto firewall integration
- **Approval**: Requires security review and firewall rule provisioning

## Architecture Overview

```
┌────────────────────────────────────────────────────────────┐
│  cvs Networks (ZPA/VPN)                                 │
└────────────────┬───────────────────────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────────────────────┐
│  VPC: Functional VPC (e.g., tec-app-...)                  │
│                                                             │
│  ┌──────────────────────────────────────────────────┐    │
│  │  Web Subnets (ALB Placement)                     │    │
│  │                                                   │    │
│  │  ┌────────────────────────────────────────┐     │    │
│  │  │  Application Load Balancer            │     │    │
│  │  │  - Scheme: internal                    │     │    │
│  │  │  - HTTPS: 443 (ACM Certificate)        │     │    │
│  │  │  - Security Groups                     │     │    │
│  │  └────────────┬───────────────────────────┘     │    │
│  └───────────────┼───────────────────────────────────┘    │
│                  │                                          │
│  ┌───────────────▼───────────────────────────────────┐    │
│  │  App/EKS Subnets (Target Pods)                   │    │
│  │                                                    │    │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐ │    │
│  │  │  Pod       │  │  Pod       │  │  Pod       │ │    │
│  │  │  (Target)  │  │  (Target)  │  │  (Target)  │ │    │
│  │  └────────────┘  └────────────┘  └────────────┘ │    │
│  └────────────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────────────────────┐
│  Route53 (tec-cpe-shs-prd)                                │
│  - CNAME: myapp.ent.cvs.com → ALB DNS                 │
│  - Automatically managed by external-dns                   │
└────────────────────────────────────────────────────────────┘
```

## Prerequisites

- Kubernetes deployment created (see [How-To: Deploy Your First Application](./deploy-first-application.md))
- kubectl access configured
- ACM certificate provisioned (covered in this guide)
- Understanding of Kubernetes Services and Ingress

## Step 1: Request ACM Certificate

### Why ACM?

AWS Certificate Manager (ACM) provides free TLS/SSL certificates with automatic renewal. These certificates secure traffic between clients and your ALB.

### Request Certificate in AWS Console

1. **Navigate to ACM**: Open [AWS Certificate Manager Console](https://console.aws.amazon.com/acm/home)
2. **Select Region**: Ensure you're in the same region as your EKS cluster (e.g., `us-east-1`)
3. **Click "Request a certificate"**
4. **Choose Certificate Type**: Select "Request a public certificate"
5. **Add Domain Names**:
   - Primary: `myapp.ent.cvs.com`
   - Additional (optional): `*.myapp.ent.cvs.com` (wildcard for subdomains)

### Validation Method

**Choose DNS Validation** (recommended):
- AWS provides CNAME records to add to Route53
- Validation happens automatically if Route53 hosted zone exists
- Certificate auto-renews without manual intervention

### Complete DNS Validation

1. **Click "Create records in Route53"** button
   - If your account has Route53 hosted zone access, records are created automatically
   - If not, contact your network team or [Cloud Support](http://cvs.info/CloudRequests) with the CNAME records

2. **Wait for Validation**:
   - Status changes from "Pending validation" to "Issued"
   - Typically takes 5-30 minutes
   - Refresh the ACM console page to check status

### Note Certificate ARN

Once issued, copy the certificate ARN:
```
arn:aws:acm:us-east-1:123456789012:certificate/abc123de-4567-890a-bcde-f12345678901
```

You'll need this ARN in your Ingress annotations.

## Step 2: Create Kubernetes Service

Create a ClusterIP service for your application.

**manifests/service.yaml**:
```yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp-service
  namespace: app
spec:
  type: ClusterIP
  selector:
    app: myapp
  ports:
  - name: http
    protocol: TCP
    port: 80
    targetPort: 8080
```

Apply the service:
```bash
kubectl apply -f manifests/service.yaml
```

**Important**: Use `type: ClusterIP` for ALB ingress. Do NOT use `type: LoadBalancer` as it creates a Classic Load Balancer instead of an ALB.

## Step 3: Create Ingress for Internal Service

### Basic Internal HTTPS Ingress

**manifests/ingress-internal.yaml**:
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp-ingress
  namespace: app
  annotations:
    # AWS Load Balancer Controller annotations
    alb.ingress.kubernetes.io/scheme: internal
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/load-balancer-name: 'myapp'

    # HTTPS configuration
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
    alb.ingress.kubernetes.io/certificate-arn: "arn:aws:acm:us-east-1:123456789012:certificate/abc123de-4567-890a-bcde-f12345678901"

    # Security
    alb.ingress.kubernetes.io/ssl-policy: ELBSecurityPolicy-TLS-1-2-2017-01

    # Health checks
    alb.ingress.kubernetes.io/healthcheck-protocol: HTTP
    alb.ingress.kubernetes.io/healthcheck-port: traffic-port
    alb.ingress.kubernetes.io/healthcheck-path: /health
    alb.ingress.kubernetes.io/healthcheck-interval-seconds: '15'
    alb.ingress.kubernetes.io/healthcheck-timeout-seconds: '5'
    alb.ingress.kubernetes.io/healthy-threshold-count: '2'
    alb.ingress.kubernetes.io/unhealthy-threshold-count: '2'

    # external-dns annotation for automatic Route53 DNS
    external-dns.alpha.kubernetes.io/hostname: myapp.ent.cvs.com

spec:
  ingressClassName: "alb"
  rules:
  - host: myapp.ent.cvs.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp-service
            port:
              number: 80
```

### Apply Ingress

```bash
kubectl apply -f manifests/ingress-internal.yaml
```

### Monitor ALB Creation

```bash
# Watch ingress status
kubectl get ingress myapp-ingress -n app -w

# After 2-3 minutes, ADDRESS field populates with ALB DNS
kubectl get ingress myapp-ingress -n app
```

**Expected output**:
```
NAME             CLASS   HOSTS                   ADDRESS                                              PORTS   AGE
myapp-ingress    alb     myapp.ent.cvs.com    internal-myapp-123456789.us-east-1.elb.amazonaws.com 80      3m
```

## Step 4: Verify DNS Configuration

The external-dns controller automatically creates a CNAME record in Route53.

### Check DNS Record Creation

```bash
# Query Route53 for the CNAME record
aws route53 list-resource-record-sets \
  --hosted-zone-id <HOSTED_ZONE_ID> \
  --query "ResourceRecordSets[?Name=='myapp.ent.cvs.com.']"
```

**Expected output**:
```json
[
  {
    "Name": "myapp.ent.cvs.com.",
    "Type": "CNAME",
    "TTL": 300,
    "ResourceRecords": [
      {
        "Value": "internal-myapp-123456789.us-east-1.elb.amazonaws.com"
      }
    ]
  }
]
```

### Test DNS Resolution

```bash
# From a machine on cvs network
nslookup myapp.ent.cvs.com

# Or use dig
dig myapp.ent.cvs.com
```

**Note**: DNS propagation can take up to 5 minutes.

## Step 5: Test Service Access

### Test HTTPS Endpoint

```bash
# From cvs network (ZPA enabled or AWS Workspace)
curl -v https://myapp.ent.cvs.com/

# Check TLS certificate
openssl s_client -connect myapp.ent.cvs.com:443 -servername myapp.ent.cvs.com
```

### Verify in Browser

1. Open browser (must be on cvs network)
2. Navigate to `https://myapp.ent.cvs.com`
3. Verify:
   - Page loads successfully
   - Certificate is valid (no browser warnings)
   - URL shows padlock icon (secure connection)

## Advanced Configurations

### HTTP to HTTPS Redirect

Force all HTTP traffic to redirect to HTTPS:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP":80}, {"HTTPS":443}]'
    alb.ingress.kubernetes.io/ssl-redirect: '443'
```

### Multiple Host Names (Virtual Hosting)

Serve multiple domains from one ALB:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/certificate-arn: "arn:aws:acm:us-east-1:123456789012:certificate/cert1,arn:aws:acm:us-east-1:123456789012:certificate/cert2"
    external-dns.alpha.kubernetes.io/hostname: app1.ent.cvs.com,app2.ent.cvs.com

spec:
  rules:
  - host: app1.ent.cvs.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app1-service
            port:
              number: 80
  - host: app2.ent.cvs.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app2-service
            port:
              number: 80
```

### Path-Based Routing

Route different URL paths to different services:

```yaml
spec:
  rules:
  - host: myapp.ent.cvs.com
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 80
      - path: /web
        pathType: Prefix
        backend:
          service:
            name: web-service
            port:
              number: 80
      - path: /
        pathType: Prefix
        backend:
          service:
            name: default-service
            port:
              number: 80
```

### Custom Health Check Path

If your application has a dedicated health endpoint:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/healthcheck-path: /api/v1/health
    alb.ingress.kubernetes.io/success-codes: '200,201'
```

### Backend Protocol (HTTPS to Pods)

If pods serve HTTPS (uncommon):

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/backend-protocol: HTTPS
```

### Sticky Sessions

Maintain client session affinity:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/target-group-attributes: stickiness.enabled=true,stickiness.lb_cookie.duration_seconds=3600
```

### NLB LoadBalancer Service

For TCP/UDP workloads that need a Network Load Balancer (e.g. P2P, gRPC, raw TCP), use `type: LoadBalancer` with the `service.beta.kubernetes.io/` annotation family instead of an ALB Ingress.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp-nlb
  namespace: app
  annotations:
    service.beta.kubernetes.io/aws-load-balancer-type: external
    service.beta.kubernetes.io/aws-load-balancer-nlb-target-type: ip
    service.beta.kubernetes.io/aws-load-balancer-scheme: internal
    service.beta.kubernetes.io/aws-load-balancer-ip-address-type: ipv4
    service.beta.kubernetes.io/aws-load-balancer-attributes: load_balancing.cross_zone.enabled=true
    # Valid NLB target-group-attributes (LBC v2.17+):
    service.beta.kubernetes.io/aws-load-balancer-target-group-attributes: preserve_client_ip.enabled=true
spec:
  type: LoadBalancer
  selector:
    app: myapp
  ports:
  - name: tcp
    protocol: TCP
    port: 30303
    targetPort: 30303
```

> **Warning — NLB target-group-attributes compatibility (LBC v2.17+)**
>
> NLB target groups support only a subset of target-group-attributes. Using unsupported attributes causes LBC to emit `SyncLoadBalancerFailed` in a continuous loop, leaving the NLB with **0 registered targets** — a silent outage with no obvious error on the NLB itself.
>
> **Not supported on NLB target groups:**
> - `deregistration_delay.timeout_seconds` — ALB only
> - `deregistration_delay.connection_termination.enabled` — ALB only
> - `stickiness.enabled` — NLB does not support stickiness
> - `stickiness.type` — NLB does not support stickiness
>
> **Supported on NLB target groups:**
> - `preserve_client_ip.enabled=true|false`
> - `proxy_protocol_v2.enabled=true|false`
>
> If you need session affinity, use an ALB Ingress with `alb.ingress.kubernetes.io/target-group-attributes: stickiness.enabled=true,stickiness.lb_cookie.duration_seconds=3600` instead.

### Custom Security Groups

Attach additional security groups to ALB:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/security-groups: sg-abc123def,sg-456ghi789
```

### Access Logging

Enable ALB access logs to S3:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/load-balancer-attributes: access_logs.s3.enabled=true,access_logs.s3.bucket=my-alb-logs-bucket,access_logs.s3.prefix=myapp
```

## Internet-Facing Services (External)

### Special Requirements for External Exposure

> See [Explanation: Network Topology](../explanation/network-topology.md) for a detailed breakdown of the full traffic path, what is managed in `tec-sec-sec-prd`, and how to debug across the account boundary.

1. **Security Review**: Required before exposing any service to the internet
2. **NLB in tec-sec-sec-prd**: Internet-facing NLB fronts your internal NLB via a Palo Alto firewall pair — provisioned via AskIT ticket
3. **Palo Alto Firewall Rules**: Traffic routed through firewall for inspection and NAT
4. **WAF Configuration**: Web Application Firewall recommended for HTTP/HTTPS

### Request External Exposure

**Contact**: [Cloud Security Team](http://cvs.info/CloudRequests)

**Provide**:
- Application name and business justification
- Expected traffic volume
- Security requirements (authentication, WAF rules)
- Target ALB ARN
- Desired external DNS name

### Internet-Facing Ingress Configuration

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp-external-ingress
  namespace: app
  annotations:
    # External ALB
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/load-balancer-name: 'myapp-external'

    # HTTPS with ACM
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
    alb.ingress.kubernetes.io/certificate-arn: "arn:aws:acm:us-east-1:123456789012:certificate/external-cert"

    # Security
    alb.ingress.kubernetes.io/ssl-policy: ELBSecurityPolicy-TLS-1-2-Ext-2018-06
    alb.ingress.kubernetes.io/wafv2-acl-arn: "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/myapp-waf/abc123"

    # DO NOT use external-dns for internet-facing services
    # DNS managed by Network team in tec-sec-sec-prd

spec:
  ingressClassName: "alb"
  rules:
  - host: myapp.cvs.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp-service
            port:
              number: 80
```

**Important**: Do NOT use `external-dns.alpha.kubernetes.io/hostname` annotation for internet-facing services. DNS is managed centrally by the Network team.

## Ingress Examples from Demo App

The TakedaEKSClusterResources module includes a demo 2048 game application showing real-world ingress configuration.

### View Demo Manifests

```bash
# Clone the repository (if not already available)
git clone https://github.com/cvs/terraform-aws-EKSClusterResources.git

# View demo app manifests
cd terraform-aws-EKSClusterResources/demo-app/manifest
ls -la
```

### Demo Files

- **[2048-demo-deployment.yml](https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/demo-app/manifest/2048-demo-deployment.yml)**: Kubernetes deployment
- **[2048-demo-service.yml](https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/demo-app/manifest/2048-demo-service.yml)**: ClusterIP service
- **[2048-demo-ingress.yml](https://github.com/cvs/terraform-aws-EKSClusterResources/blob/main/demo-app/manifest/2048-demo-ingress.yml)**: Complete ALB ingress with external-dns

### Deploy Demo App

```bash
kubectl create namespace demo

kubectl apply -f 2048-demo-deployment.yml -n demo
kubectl apply -f 2048-demo-service.yml -n demo
kubectl apply -f 2048-demo-ingress.yml -n demo

# Monitor ingress creation
kubectl get ingress -n demo -w
```

## Troubleshooting

### Issue: NLB has 0 targets / SyncLoadBalancerFailed loop

**Symptoms**: NLB is `Active` in the AWS console but has no registered targets. Service events show repeated `SyncLoadBalancerFailed` entries.

**Diagnose**:
```bash
kubectl get events -n <namespace> --field-selector reason=SyncLoadBalancerFailed \
  --sort-by='.lastTimestamp'
```

The event message will name the offending annotation attribute (e.g. `invalid target group attribute: stickiness.enabled`).

**Fix**: Remove the invalid attribute(s) from `aws-load-balancer-target-group-attributes`:
```bash
kubectl annotate svc <service-name> -n <namespace> --overwrite \
  'service.beta.kubernetes.io/aws-load-balancer-target-group-attributes=preserve_client_ip.enabled=true'
```

LBC reconciles within ~10 seconds and targets register immediately. See the NLB section under [Advanced Configurations](#nlb-loadbalancer-service) for the supported attribute list.

### Issue: Ingress Created But No ALB

**Check ALB controller logs**:
```bash
kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller --tail=100
```

**Common causes**:
- Invalid annotations (check syntax)
- Insufficient IAM permissions for ALB controller
- Subnet tags missing for ALB placement

**Verify subnet tags**:
```bash
# Web subnets must have these tags:
# kubernetes.io/role/elb=1 (for internet-facing)
# kubernetes.io/role/internal-elb=1 (for internal)
```

### Issue: ALB Created But Targets Unhealthy

**Check target group health**:
```bash
# Get ALB ARN from ingress
kubectl describe ingress myapp-ingress -n app

# Find target group ARN in AWS Console ALB page
# Check target health
aws elbv2 describe-target-health --target-group-arn <TG_ARN>
```

**Common causes**:
- Health check path returns non-200 status
- Security group blocking traffic from ALB to pods
- Pod not ready or crashing

**Verify security groups**:
```bash
# Node security group must allow inbound from ALB security group
# Check: EC2 > Security Groups > EKS node group security group
```

### Issue: Certificate Not Attaching to ALB

**Verify certificate**:
```bash
# Check certificate status
aws acm describe-certificate --certificate-arn <CERT_ARN>

# Ensure status is "ISSUED"
# Ensure certificate is in same region as ALB
```

### Issue: DNS Not Resolving

**Check external-dns logs**:
```bash
kubectl logs -n kube-system -l app.kubernetes.io/name=external-dns --tail=100
```

**Common causes**:
- external-dns controller not running
- IAM permissions missing for Route53 updates
- Incorrect hosted zone configuration

**Verify Route53 hosted zone**:
```bash
# List hosted zones
aws route53 list-hosted-zones

# Verify hosted zone exists for your domain (e.g., ent.cvs.com)
```

### Issue: Cannot Access Service from Browser

**Verify network access**:
```bash
# Ensure you're on cvs network (ZPA enabled or AWS Workspace)
# Test connectivity to ALB directly
curl -v https://internal-myapp-123456789.us-east-1.elb.amazonaws.com
```

**Check security group rules**:
- ALB security group allows inbound 443 from cvs CIDR ranges
- Node security group allows inbound from ALB security group

## Best Practices

### Use Descriptive ALB Names

```yaml
alb.ingress.kubernetes.io/load-balancer-name: 'myapp-prod-api'
```

This makes ALBs easier to identify in AWS Console.

### Implement Health Checks

Always configure proper health check endpoints in your application:

```python
# Python Flask example
@app.route('/health')
def health():
    # Perform health checks (DB connection, cache, etc.)
    return {'status': 'healthy'}, 200
```

### Use Strong TLS Policies

For production, use modern TLS policies:

```yaml
alb.ingress.kubernetes.io/ssl-policy: ELBSecurityPolicy-FS-1-2-Res-2020-10
```

### Monitor ALB Metrics

Set up CloudWatch alarms for:
- Target response time
- Target 5XX error count
- Unhealthy host count
- Request count

### Tag Your Resources

ALB controller automatically tags resources with cluster info, but you can add custom tags:

```yaml
alb.ingress.kubernetes.io/tags: 'Environment=production,Application=myapp,CostCenter=12345'
```

## Next Steps

- [How-To: Set Up CI/CD Pipeline](./cicd-github-actions.md)
- [How-To: Deploy Your First Application](./deploy-first-application.md)
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — known errors and resolutions

## Related Documentation

### In this repo

- [Explanation: Network Topology](../explanation/network-topology.md) — full traffic path for internal and external services, the tec-sec-sec-prd account, and cross-boundary debugging
- [How-To: Deploy Your First Application](./deploy-first-application.md) — ALB ingress basics
- [How-To: IRSA — AWS Access from Pods](./irsa-aws-access.md) — grant pods IAM permissions without credentials
- [Demo: NLB LoadBalancer Service](../../demo-app/manifest/service/2048-demo-service.yml) — annotated NLB manifest with compatibility warnings
- [Demo: ALB Ingress](../../demo-app/manifest/ingress/2048-demo-ingress.yml) — minimal ALB ingress example
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
- [cvs EKS Standard: Network Configuration](../reference/cvs-eks-standard.md#network)

### AWS Load Balancer Controller

- [LBC: Ingress annotations](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/)
- [LBC: Service annotations (NLB)](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/annotations/)
- [LBC: NLB — supported target group attributes](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/nlb/#target-group-attributes)
- [LBC: Migration guide v2.x](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/upgrade/upgrade/)

### AWS

- [AWS: Network Load Balancer concepts](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/introduction.html)
- [AWS: Application Load Balancer concepts](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/introduction.html)
- [AWS: NLB target group attributes](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-target-groups.html#target-group-attributes)
- [AWS: ACM — Request a certificate](https://docs.aws.amazon.com/acm/latest/userguide/gs-acm-request-public.html)
- [AWS: EKS — ALB Ingress getting started](https://docs.aws.amazon.com/eks/latest/userguide/alb-ingress.html)
- [AWS: EKS — Network Load Balancing](https://docs.aws.amazon.com/eks/latest/userguide/network-load-balancing.html)

### Kubernetes & external-dns

- [Kubernetes: Ingress concepts](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Kubernetes: Service types](https://kubernetes.io/docs/concepts/services-networking/service/#publishing-services-service-types)
- [external-dns: AWS tutorial](https://kubernetes-sigs.github.io/external-dns/latest/tutorials/aws/)
