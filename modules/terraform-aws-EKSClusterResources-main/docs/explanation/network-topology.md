# Network Topology: How Traffic Reaches Your EKS Services

This document explains the full network path for traffic reaching services running on a cvs EKS cluster — from a client on the internet or corporate network, through the AWS and firewall infrastructure in `tec-sec-sec-prd`, to the pod in your application account.

Understanding this path is important when debugging connectivity issues, because the components in `tec-sec-sec-prd` are managed by the Network/Security team via ServiceNow tickets — you cannot see or change them yourself.

---

## The Two Traffic Patterns

### Pattern 1 — Internal (cvs corporate network only)

Used for internal tools, APIs, and admin portals accessible via ZPA or VPN.

```
User (ZPA / corporate VPN)
        │ HTTPS:443
        ▼
Internal ALB  ←── provisioned by LBC in your application account
(internal scheme, web subnets)
        │ HTTP/HTTPS → pod IP
        ▼
EKS pod  (app subnets)
```

This is the simpler path. Everything lives in your application account. The ALB is created automatically by the AWS Load Balancer Controller when you apply an Ingress with `alb.ingress.kubernetes.io/scheme: internal`. DNS is managed automatically by external-dns.

**You own everything in this path.** When something breaks, check LBC logs and target group health in your own account.

---

### Pattern 2 — External (internet-facing)

Used for services that must be reachable from the public internet — e.g. blockchain P2P nodes, public APIs, partner integrations.

```
Internet client
        │ TCP/HTTPS  (public IP, public port)
        ▼
Internet-facing NLB  ─── tec-sec-sec-prd account (656079796463)
(DEFRA*-NLB001, public EIP)       │
        │ TCP → internal port     │  ← provisioned via AskIT ticket
        ▼                         │
Palo Alto firewall pair  ─────────┘
(active/standby, e.g. palo1a/palo1b)
        │ NAT/policy → internal destination
        ▼
Internal NLB  ←── provisioned by LBC in your application account
(type: LoadBalancer, internal scheme)
        │ TCP → NodePort
        ▼
EKS node  (NodePort → pod)
        │
        ▼
EKS pod
```

---

## What Lives Where

### Your application account (e.g. `tec-man-sup-tst`)

| Resource | Who provisions it | How |
|---|---|---|
| Internal NLB | AWS Load Balancer Controller | `type: LoadBalancer` Service with `aws-load-balancer-scheme: internal` |
| NLB target group | LBC | Automatically, from Service annotations |
| Node security group rule | EKSClusterResources BB | `loadBalancerSourceRanges` on the Service → SG rule allowing the firewall LAN IP |
| EKS nodes / pods | You | Deployment manifests |

### `tec-sec-sec-prd` account (managed by Network/Security team)

| Resource | Description |
|---|---|
| Internet-facing NLB (e.g. `DEFRAPHARLT-NLB001`) | Public-facing NLB with an Elastic IP. Listener maps a public port to an internal port on the Palo Alto. |
| Palo Alto firewall pair (palo1a / palo1b) | Active/standby HA pair. Performs NAT and policy enforcement between the internet-facing NLB and your internal NLB. Each firewall has a public-facing interface and a LAN interface. |
| NAT/forwarding policy | Maps the public port on the firewall's LAN interface to your internal NLB hostname and port. |

You do **not** have console or CLI access to `tec-sec-sec-prd`. Changes are made by the Network/Security team via ServiceNow.

---

## Concrete Example (ePI Quorum P2P)

To make the topology tangible, here is a real path from the ePI Quorum incident (TST environment):

```
Internet client
        │ TCP:30303 → 3.77.87.252 (public EIP)
        ▼
DEFRAPHARLT-NLB001  (tec-sec-sec-prd / 656079796463)
  listener: TCP:30303 → palo1b port 8599
        │
        ▼
Palo Alto palo1b  (i-0dbfaa92adee6efd2)
  LAN interface: 10.214.254.168
  NAT policy: port 8599 → internal NLB TCP:30303
        │
        ▼
Internal NLB  (tec-man-sup-tst / 711809445419)
  DNS: a37eb2e7e774e43a7b272dcd2e87e9cb-95c29a2d43406f7d.elb.eu-central-1.amazonaws.com
  IP:  10.107.109.242
  listener: TCP:30303 → NodePort:30277
        │
        ▼
EKS node i-006e0a3531aa775aa  (10.107.109.57)
  NodePort 30277 → pod
        │
        ▼
quorum-58d747c7ff-kmh24  (100.64.104.58:30303)
```

**Node security group rules for port 30277:**

| Source | Purpose |
|---|---|
| `10.107.108.0/22` | NLB subnets — health checks |
| `10.214.254.168/32` | palo1b LAN — active client traffic |
| `10.214.254.139/32` | palo1a LAN — standby firewall |

These are set by adding the firewall LAN CIDR(s) to `loadBalancerSourceRanges` on your `LoadBalancer` Service:

```yaml
spec:
  type: LoadBalancer
  loadBalancerSourceRanges:
    - 10.214.254.168/32   # palo1b LAN (active)
    - 10.214.254.139/32   # palo1a LAN (standby)
    - 10.107.108.0/22     # NLB subnet (health checks)
```

The LBC translates `loadBalancerSourceRanges` into node security group ingress rules automatically.

---

## Requesting External Exposure (the AskIT ticket)

When you raise a ServiceNow/AskIT ticket to expose a service externally, the Network team provisions:

1. A listener rule on the internet-facing NLB mapping a public port to a firewall port.
2. A NAT/forwarding policy on the Palo Alto pair mapping that firewall port to your internal NLB hostname and port.
3. A firewall security policy permitting the traffic flow.

**What you must provide in the ticket:**

| Field | Example |
|---|---|
| Internal NLB DNS name | `a37eb2e7...elb.eu-central-1.amazonaws.com` |
| Internal NLB port | `30303` |
| Desired public port | `30303` (or allocated by the team) |
| Protocol | `TCP` |
| Environment | `TST` / `PRD` |
| Business justification | e.g. "Quorum P2P peering requires inbound TCP:30303 from internet partners" |

You obtain the internal NLB DNS name from your Service after LBC has provisioned it:

```bash
kubectl get svc <service-name> -n <namespace> \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

---

## Debugging the External Path

Because the path crosses account boundaries, you need to isolate which segment is failing.

### Step 1 — Confirm the internal NLB has healthy targets

```bash
# Get the target group ARN from the AWS console or:
aws elbv2 describe-target-groups --region <region> \
  --query "TargetGroups[?contains(TargetGroupName,'<service-name>')]"

aws elbv2 describe-target-health \
  --target-group-arn <tg-arn> \
  --region <region>
```

If targets are `unhealthy` or there are 0 targets — the problem is in **your account**. Check LBC logs and Service annotations first.

```bash
kubectl get events -n <namespace> --field-selector reason=SyncLoadBalancerFailed \
  --sort-by='.lastTimestamp'
```

### Step 2 — Confirm the internal NLB accepts connections from within the VPC

Launch a temporary EC2 in the same VPC (or use an existing bastion/SSM session) and connect directly to the internal NLB:

```bash
# TCP test
nc -zvw5 <internal-nlb-dns> <port>

# Or curl for HTTP
curl -sv --connect-timeout 5 http://<internal-nlb-dns>:<port>
```

If this succeeds, the internal NLB and your pods are healthy. The problem is in the `tec-sec-sec-prd` path.

### Step 3 — The firewall / external NLB path (raise a ticket)

If Step 2 passes but the public endpoint still times out, the issue is in `tec-sec-sec-prd`:

- **Stale firewall session** — after a period of no healthy NLB targets, the Palo Alto may mark the destination as unreachable and hold a dead session. The Network team must clear the session table entry for the flow.
- **NAT policy misconfiguration** — the firewall port mapping may be wrong or missing.
- **Listener not active on the external NLB** — the public NLB listener may not exist or may be pointing to the wrong target.

Raise a ServiceNow ticket with:
- The public IP and port that is failing (`3.77.87.252:30303`)
- The internal NLB DNS and port that you have confirmed is healthy
- A request to verify the NAT/forwarding policy and clear any stale session table entries for the flow

---

## Key Points

- **The internal NLB is in your account** — you can see it, debug it, and fix Service annotation issues yourself.
- **The internet-facing NLB and Palo Alto are in `tec-sec-sec-prd`** — you cannot access these; raise a ticket.
- **Stale firewall sessions are a real failure mode** — if your internal NLB was unhealthy for an extended period (days), the firewall may need a session reset even after you fix the underlying problem.
- **`loadBalancerSourceRanges` is how you authorise the firewall** — the firewall LAN IPs must be in this list or the node SG will drop the traffic before it reaches the NodePort.
- **Verify each segment independently** before escalating — a VPC-internal `nc` test is the fastest way to isolate which side of the boundary is broken.

---

## Related Documentation

### In this repo

- [How-To: Troubleshoot Network Connectivity](../how-to/troubleshoot-network-connectivity.md) — hop-by-hop diagnosis for both ALB and NLB paths, with escalation guidance for the tec-sec-sec-prd boundary
- [How-To: Troubleshoot Pod Health](../how-to/troubleshoot-pod-health.md) — Pending, CrashLoopBackOff, OOMKilled, probe failures
- [How-To: Expose Services with ALB, NLB, ACM and DNS](../how-to/expose-services-with-alb.md) — Service and Ingress manifests, NLB annotation reference, troubleshooting
- [How-To: Deploy Your First Application](../how-to/deploy-first-application.md) — basic ALB ingress walkthrough
- [Demo: NLB LoadBalancer Service](../../demo-app/manifest/service/2048-demo-service.yml) — annotated NLB manifest with LBC v2.17 compatibility warnings
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions

### AWS Load Balancer Controller

- [LBC: Service annotations (NLB)](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/annotations/)
- [LBC: NLB target group attributes](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/nlb/#target-group-attributes)
- [LBC: Network Load Balancing on EKS](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/service/nlb/)

### AWS

- [AWS: EKS — Network Load Balancing](https://docs.aws.amazon.com/eks/latest/userguide/network-load-balancing.html)
- [AWS: Network Load Balancer concepts](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/introduction.html)
- [AWS: NLB target group attributes](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-target-groups.html#target-group-attributes)
- [AWS: elbv2 describe-target-health CLI reference](https://docs.aws.amazon.com/cli/latest/reference/elbv2/describe-target-health.html)
- [AWS: Security groups for NLB](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-security-groups.html)

### Kubernetes

- [Kubernetes: Service type LoadBalancer](https://kubernetes.io/docs/concepts/services-networking/service/#loadbalancer)
- [Kubernetes: loadBalancerSourceRanges](https://kubernetes.io/docs/concepts/services-networking/service/#aws-nlb-support)
