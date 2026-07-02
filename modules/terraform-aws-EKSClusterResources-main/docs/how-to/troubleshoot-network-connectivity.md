# How-To: Troubleshoot Network Connectivity

Step-by-step network path debugging for services running on cvs EKS — from client to pod, hop by hop.

**Prerequisite**: Cluster access working ([setup-cluster-access.md](setup-cluster-access.md))  
**See also**: [Troubleshoot Pod Health](./troubleshoot-pod-health.md) — if the network path is confirmed healthy but the service still returns errors or doesn't respond, the problem is likely in the pod itself.

> **Mode 2 teams — promotion gate**: If a connectivity issue exists in dev, **do not promote to tst or prd** until it is fully resolved and understood. The same misconfiguration will follow the upgrade and cause an outage in higher environments. Resolve and verify in dev first.

---

## Which pattern are you debugging?

```
Are you trying to reach the service from...

  the cvs corporate network / ZPA?
        │
        └─► Pattern 1 — Internal ALB  →  jump to §1
  
  the public internet?
        │
        └─► Pattern 2 — External NLB → Firewall → Internal NLB  →  jump to §2
```

See [Explanation: Network Topology](../explanation/network-topology.md) for a full diagram of both paths.

---

## Pattern 1 — Internal ALB (corporate network)

```
Client (ZPA/VPN)
    │
    ▼
[A] DNS resolution
    │
    ▼
[B] Internal ALB  (your account)
    │
    ▼
[C] Target group / pod reachability
    │
    ▼
[D] Pod  →  see Troubleshoot Pod Health if you get here
```

### [A] DNS not resolving

**Check**:
```bash
# From a machine on the cvs network
nslookup myapp.ent.example.com
dig myapp.ent.example.com
```

**Expected**: Returns the ALB DNS name or its IP(s).

**If NXDOMAIN or no answer**:
```bash
# Check external-dns has created the record
kubectl logs -n kube-system -l app.kubernetes.io/name=external-dns --tail=50

# Check the annotation is present on the Ingress or Service
kubectl get ingress <ingress-name> -n <namespace> -o jsonpath='{.metadata.annotations}'
kubectl get svc <svc-name> -n <namespace> -o jsonpath='{.metadata.annotations}'
# Look for: external-dns.alpha.kubernetes.io/hostname
```

**Common causes**:
- `external-dns.alpha.kubernetes.io/hostname` annotation missing or wrong hostname
- external-dns pod not running (`kubectl get pods -n kube-system -l app.kubernetes.io/name=external-dns`)
- Hosted zone mismatch — the hostname must be under a zone external-dns is configured to manage
- Record created but TTL not yet expired — wait 5 minutes and retry

---

### [B] ALB not provisioned or not reachable

**Check the Ingress**:
```bash
kubectl get ingress <ingress-name> -n <namespace>
# ADDRESS column should be populated with the ALB DNS name (takes 2–3 min after creation)

kubectl describe ingress <ingress-name> -n <namespace>
# Look for Events — errors from the LBC will appear here
```

**Check LBC logs**:
```bash
kubectl logs -n kube-system \
  -l app.kubernetes.io/name=aws-load-balancer-controller \
  --tail=100
```

**If ADDRESS is empty after 5 minutes**:
- Invalid or missing required annotations — check `alb.ingress.kubernetes.io/scheme` and `alb.ingress.kubernetes.io/target-type` are present
- Subnet tags missing — web subnets need `kubernetes.io/role/internal-elb=1` for internal ALBs
- LBC IAM permissions — LBC role may be missing `elasticloadbalancing:*` permissions

**If ALB exists but connection times out from your machine**:
```bash
# Test from within the VPC first to isolate client-side vs ALB-side
# (use an EC2 with SSM access in the same VPC)
curl -sv --connect-timeout 5 https://<alb-dns-name>
```

If it works from within the VPC but not from your laptop:
- ZPA/VPN not connected or not routing the relevant subnet
- ALB security group not allowing inbound from cvs network CIDR — the BB uses the `cvs-internal` prefix list; verify it is attached to the ALB SG

---

### [C] ALB reachable but targets unhealthy

**Find the target group**:
```bash
# Get the ALB ARN from the ingress
ALB_ARN=$(aws elbv2 describe-load-balancers --region <region> \
  --query "LoadBalancers[?contains(DNSName,'<alb-dns-fragment>')].LoadBalancerArn" \
  --output text)

# List its target groups
aws elbv2 describe-target-groups \
  --load-balancer-arn $ALB_ARN \
  --region <region>

# Check health of each
aws elbv2 describe-target-health \
  --target-group-arn <tg-arn> \
  --region <region>
```

**If targets are `unhealthy`**:
```bash
# The HealthCheckDescription field in the response explains why
# Common reasons:
#   "Health checks failed with these codes: [...]"  → health check path returns wrong status
#   "Connection refused"                             → pod not listening on the expected port
#   "Request timeout"                               → node SG blocking ALB → node traffic
```

**Verify health check config matches your app**:
```bash
kubectl describe ingress <ingress-name> -n <namespace> | grep -i health
# alb.ingress.kubernetes.io/healthcheck-path must return HTTP 200
# alb.ingress.kubernetes.io/healthcheck-port must match the container port
```

**Verify node security group allows ALB → node traffic**:
```bash
# The node SG must allow inbound from the ALB SG on the target port
# LBC manages this automatically for ip target-type — check if LBC is reconciling cleanly
kubectl logs -n kube-system \
  -l app.kubernetes.io/name=aws-load-balancer-controller \
  --tail=100 | grep -i "security group"
```

If targets are healthy but requests still fail, the problem is in the pod — see [Troubleshoot Pod Health](./troubleshoot-pod-health.md).

---

## Pattern 2 — External NLB (internet-facing)

```
Internet client
    │
    ▼
[A] Public DNS / EIP reachable?
    │
    ▼
[B] Internet-facing NLB  (tec-sec-sec-prd — not your account)
    │
    ▼
[C] Palo Alto firewall NAT/policy  (tec-sec-sec-prd — not your account)
    │
    ▼
[D] Internal NLB — healthy targets?  (your account)
    │
    ▼
[E] Node security group — firewall IPs allowed?  (your account)
    │
    ▼
[F] NodePort → pod  →  see Troubleshoot Pod Health if you get here
```

**Strategy**: Work from the inside out. Confirm [D] and [E] first — these are in your account and you can fix them yourself. Only escalate to the Network team once you have confirmed [D] and [E] are healthy.

---

### [D] Internal NLB — healthy targets (start here)

**Find the internal NLB target group**:
```bash
# Get the NLB DNS name from your Service
kubectl get svc <svc-name> -n <namespace> \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

# Find the target group
aws elbv2 describe-target-groups --region <region> \
  --query "TargetGroups[?contains(TargetGroupName,'<svc-name-fragment>')].[TargetGroupArn,TargetGroupName,HealthCheckPort]" \
  --output table

# Check health
aws elbv2 describe-target-health \
  --target-group-arn <tg-arn> \
  --region <region>
```

**If 0 targets registered**:
```bash
# Check for LBC reconciliation errors
kubectl get events -n <namespace> \
  --field-selector reason=SyncLoadBalancerFailed \
  --sort-by='.lastTimestamp'

# Check LBC logs
kubectl logs -n kube-system \
  -l app.kubernetes.io/name=aws-load-balancer-controller \
  --tail=100
```

Most common cause: invalid `aws-load-balancer-target-group-attributes` annotation — see [expose-services-with-alb.md: SyncLoadBalancerFailed](./expose-services-with-alb.md#issue-nlb-has-0-targets--syncloadbalancerfailed-loop).

**If targets are registered but `unhealthy`**:

The NLB health check probes the NodePort from the NLB subnets. For this to work:
- The node SG must allow inbound from the NLB subnet CIDR on the NodePort (LBC manages this automatically from `loadBalancerSourceRanges`)
- The pod must be running and listening on the expected port

Check the pod first: [Troubleshoot Pod Health](./troubleshoot-pod-health.md).

---

### [E] Node security group — firewall IPs authorised

The Palo Alto firewall's LAN interface IP(s) must be in `loadBalancerSourceRanges` on the Service, or the node SG will drop the traffic before it reaches the NodePort.

**Check the Service**:
```bash
kubectl get svc <svc-name> -n <namespace> \
  -o jsonpath='{.spec.loadBalancerSourceRanges}'
```

**Expected**: The firewall LAN IP(s) are present, e.g.:
```json
["10.214.254.168/32","10.214.254.139/32","10.107.108.0/22"]
```

If the firewall LAN IPs are missing, add them and re-apply the Service manifest. LBC will update the node SG rule automatically within ~30 seconds.

**Verify the node SG rule was applied**:
```bash
# Get the node security group ID
NODE_SG=$(aws eks describe-cluster --name <cluster-name> --region <region> \
  --query 'cluster.resourcesVpcConfig.clusterSecurityGroupId' --output text)

# List inbound rules
aws ec2 describe-security-groups \
  --group-ids $NODE_SG \
  --region <region> \
  --query 'SecurityGroups[0].IpPermissions[?contains(IpRanges[].CidrIp, `10.214.254.168`)]'
```

---

### [D+E confirmed healthy] — Test VPC-internal connectivity

Before escalating to the Network team, confirm the internal NLB actually accepts connections from within the VPC. This proves the problem is upstream (in `tec-sec-sec-prd`) and not in your account.

**Option A — use an existing pod with network tools**:
```bash
kubectl run nettest --image=nicolaka/netshoot --rm -it --restart=Never -- \
  nc -zvw5 <internal-nlb-dns> <port>
```

**Option B — use SSM on an existing EC2 in the VPC**:
```bash
# From an SSM session on any EC2 in the VPC
nc -zvw5 <internal-nlb-dns> <port>
# or
curl -sv --connect-timeout 5 http://<internal-nlb-dns>:<port>
```

**Expected**: `Connection to <host> <port> port [tcp/*] succeeded!`

If this **succeeds** — your internal NLB is healthy and the problem is in [B] or [C] (the `tec-sec-sec-prd` path). Proceed to escalation below.

If this **fails** — the problem is still in your account. Re-check [D] and [E], then check [Troubleshoot Pod Health](./troubleshoot-pod-health.md).

---

### [A–C] Internet-facing NLB and firewall (escalate to Network team)

You cannot access `tec-sec-sec-prd` directly. Once you have confirmed [D] and [E] are healthy, raise a ServiceNow ticket.

**What to include in the ticket**:

| Field | What to provide |
|---|---|
| Public endpoint failing | e.g. `3.77.87.252:30303` |
| Internal NLB DNS | from `kubectl get svc` — the `.status.loadBalancer.ingress[0].hostname` |
| Internal NLB port | the port your Service listens on |
| Confirmed healthy | "VPC-internal `nc` test to internal NLB succeeds" |
| Suspected cause | stale firewall session / NAT policy / listener missing |

**Ask the Network team to verify**:
1. The listener on the internet-facing NLB maps the public port to the firewall port correctly
2. The NAT/forwarding policy on the active Palo Alto unit maps the firewall port to the internal NLB
3. The firewall security policy permits the flow
4. No stale session table entry exists for the flow (particularly if the internal NLB was unhealthy for an extended period — the firewall may hold a dead session and need a `clear session` for the flow)

**How to reach the firewall team**:

Raise an AskIT ticket using the [Firewall Change Request](https://cvs.service-now.com/AskIT?id=sc_cat_item&table=sc_cat_item&sys_id=5a9dbdb11b331c10cf41fd12dd4bcbf2&recordUrl=com.glideapp.servicecatalog_cat_item_view.do%3Fv%3D1&sysparm_id=5a9dbdb11b331c10cf41fd12dd4bcbf2) catalogue item, or email the firewall team directly:
- `DL.FTP-IC.Cloud.Operations.Firewall@cvs.com`
- `DL.cvs.MSS.Firewall@cvs.com`

**To check whether the public EIP/port is reachable at all**:
```bash
# From any internet-connected machine
nc -zvw5 <public-ip> <public-port>
# or
curl -sv --connect-timeout 5 http://<public-ip>:<public-port>
```

A **timeout** (not a connection refused) means either the internet-facing NLB listener is not active, or the firewall is dropping the packet. Both require the Network team.

---

## Quick reference — who owns what

| Segment | Account | Who fixes it |
|---|---|---|
| DNS record | tec-cpe-shs-prd (Route53) | external-dns (automatic) or Network team |
| Internal ALB | Your account | You (LBC, Ingress annotations) |
| Internal NLB | Your account | You (LBC, Service annotations) |
| Node security group | Your account | You (loadBalancerSourceRanges) |
| Pod / container | Your account | You — see [Troubleshoot Pod Health](./troubleshoot-pod-health.md) |
| Internet-facing NLB | tec-sec-sec-prd | Network/Security team via ServiceNow |
| Palo Alto firewall | tec-sec-sec-prd | Network/Security team via ServiceNow |

---

## References

- [Explanation: Network Topology](../explanation/network-topology.md) — architecture diagrams and ownership for both traffic patterns
- [How-To: Expose Services with ALB, NLB, ACM and DNS](./expose-services-with-alb.md) — Service and Ingress manifests, annotation reference
- [How-To: Troubleshoot Pod Health](./troubleshoot-pod-health.md) — pod not running, crashing, OOMKilled, probe failures
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
- [AWS: elbv2 describe-target-health](https://docs.aws.amazon.com/cli/latest/reference/elbv2/describe-target-health.html)
- [AWS: Security groups for NLB](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-security-groups.html)
- [LBC: Service annotations (NLB)](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/annotations/)
- [LBC: Ingress annotations (ALB)](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/)
