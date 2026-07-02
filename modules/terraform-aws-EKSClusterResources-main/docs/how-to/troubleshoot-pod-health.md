# How-To: Troubleshoot Pod Health

Step-by-step diagnosis for pods that are not running, not ready, crashing, or returning errors on cvs EKS clusters.

**Prerequisite**: Cluster access working ([setup-cluster-access.md](setup-cluster-access.md))  
**See also**: [Troubleshoot Network Connectivity](./troubleshoot-network-connectivity.md) — if pods are healthy but the service is unreachable, the problem is likely in the network path, not the pod.

---

## Start here — what is the pod doing?

```bash
kubectl get pods -n <namespace>
```

| STATUS | Go to |
|---|---|
| `Pending` | [§1 Pod stuck in Pending](#1-pod-stuck-in-pending) |
| `Init:Error` / `Init:CrashLoopBackOff` | [§2 Init container failing](#2-init-container-failing) |
| `ImagePullBackOff` / `ErrImagePull` | [§3 Image pull failure](#3-image-pull-failure) |
| `CrashLoopBackOff` | [§4 Container crashing](#4-container-crashing-crashloopbackoff) |
| `OOMKilled` | [§5 Out of memory](#5-out-of-memory-oomkilled) |
| `Running` but not ready | [§6 Readiness / liveness probe failing](#6-readiness--liveness-probe-failing) |
| `Running` and ready but wrong responses | [§7 Application-level errors](#7-application-level-errors) |
| `Terminating` stuck | [§8 Pod stuck terminating](#8-pod-stuck-terminating) |

---

## 1. Pod stuck in Pending

The pod has been accepted by the scheduler but cannot be placed on a node.

**Check events**:
```bash
kubectl describe pod <pod-name> -n <namespace>
# Look at the Events section at the bottom
```

**Insufficient resources — no node has enough CPU/memory**:
```
Warning  FailedScheduling  0/3 nodes are available: 3 Insufficient cpu
```
The cluster autoscaler will add nodes if the node group has capacity. Check it is running and has not hit its maximum:
```bash
kubectl logs -n kube-system -l app.kubernetes.io/name=cluster-autoscaler --tail=50
```
If autoscaler is blocked, check the node group `maximum_size` in your EKSClusterResources config.

**No nodes match a node selector or affinity rule**:
```
Warning  FailedScheduling  0/3 nodes are available: 3 node(s) didn't match node selector
```
Check your pod spec:
```bash
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.spec.nodeSelector}'
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.spec.affinity}'
```
Verify the label exists on at least one node:
```bash
kubectl get nodes --show-labels
```

**PVC not bound (EBS volume pending)**:
```
Warning  FailedScheduling  pod has unbound immediate PersistentVolumeClaims
```
```bash
kubectl get pvc -n <namespace>
# STATUS should be Bound — if Pending, check the PVC events
kubectl describe pvc <pvc-name> -n <namespace>
```
EBS volumes are AZ-scoped — if no node exists in the AZ where the volume was created, the pod cannot be scheduled. See the [AZ selection guide](../explanation/availability-zone-selection.md) and [persistent storage guide](./persistent-storage.md).

**Taint/toleration mismatch**:
```
Warning  FailedScheduling  0/3 nodes are available: 3 node(s) had taint that the pod didn't tolerate
```
```bash
kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
```

---

## 2. Init container failing

```bash
kubectl describe pod <pod-name> -n <namespace>
# Look for Init Containers section — check State and Last State

kubectl logs <pod-name> -n <namespace> -c <init-container-name>
kubectl logs <pod-name> -n <namespace> -c <init-container-name> --previous
```

Common causes: init container depends on a service that is not yet available, or requires an AWS API call (e.g. Secrets Manager) and the pod's service account lacks IRSA permissions. See [irsa-aws-access.md](./irsa-aws-access.md).

---

## 3. Image pull failure

```bash
kubectl describe pod <pod-name> -n <namespace>
# Events will show the exact error
```

**`ImagePullBackOff` from JFrog Artifactory**:
```
Failed to pull image "takedaawsuseast-myrepo-docker-local.jfrog.io/myapp:1.0.1":
  unauthorized: The client does not have permission to pull the image
```
- The `privatecred` imagePullSecret may be missing, expired, or pointing to the wrong JFrog server
- Verify the secret exists: `kubectl get secret privatecred -n <namespace>`
- Re-create it: see the CI/CD guide's [imagePullSecrets section](./cicd-github-actions.md)

**`ImagePullBackOff` from ECR**:
```
Failed to pull image "123456789012.dkr.ecr.us-east-1.amazonaws.com/...": no basic auth credentials
```
ECR pulls use the node IAM role — no `imagePullSecrets` needed. If this fails:
- Confirm the image is in the same region as the cluster
- Confirm the node IAM role has `ecr:GetAuthorizationToken` and `ecr:BatchGetImage` — these are granted automatically by the BB node role

**Image tag does not exist**:
```
Error response from daemon: manifest for .../myapp:bad-tag not found
```
Verify the tag exists in the registry before deploying.

---

## 4. Container crashing (CrashLoopBackOff)

The container starts but exits immediately or shortly after. Kubernetes backs off exponentially between restarts.

**Read the logs from the last crash**:
```bash
kubectl logs <pod-name> -n <namespace> --previous
# --previous reads the logs from the terminated container, not the current restart
```

**Check the exit code**:
```bash
kubectl describe pod <pod-name> -n <namespace>
# Under "Last State": Exit Code
```

| Exit code | Meaning |
|---|---|
| `1` | Application error — check app logs |
| `2` | Misuse of shell / missing command |
| `126` / `127` | Command not found or not executable in the image |
| `128+N` | Killed by signal N (e.g. `137` = killed by SIGKILL = OOM, `143` = SIGTERM) |

**Common causes**:
- Application fails to start due to missing env var or config — check logs for startup errors
- Missing secret or ConfigMap — add `envFrom` / `env` sources and verify they exist in the namespace
- Port conflict — two containers trying to bind the same port
- Command override error — `command` / `args` in the pod spec overrides the container's `CMD`/`ENTRYPOINT`

**Check resource limits** — if the container is hitting its memory limit it will be OOMKilled (exit 137). See [§5](#5-out-of-memory-oomkilled).

---

## 5. Out of memory (OOMKilled)

```bash
kubectl describe pod <pod-name> -n <namespace>
# Look for: Last State: OOMKilled, or Reason: OOMKilled
```

**Check current memory usage before the next kill**:
```bash
kubectl top pod <pod-name> -n <namespace>
kubectl top pod <pod-name> -n <namespace> --containers
```

**Options**:
1. Increase the memory limit in your Deployment spec
2. Profile the application — unexpected heap growth often indicates a memory leak
3. If the limit is already high, the node itself may be under memory pressure: `kubectl describe node <node-name> | grep -A5 "Allocated resources"`

---

## 6. Readiness / liveness probe failing

Pod is `Running` but not ready (`READY 0/1`), or is repeatedly restarted by the liveness probe.

**Check probe events**:
```bash
kubectl describe pod <pod-name> -n <namespace>
# Events will show: Readiness probe failed / Liveness probe failed
# The message includes the HTTP status or TCP error
```

**Check probe configuration**:
```bash
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.spec.containers[0].readinessProbe}'
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.spec.containers[0].livenessProbe}'
```

**Test the probe endpoint manually from within the pod**:
```bash
kubectl exec -n <namespace> <pod-name> -- \
  wget -qO- http://localhost:<port><path>
# or
kubectl exec -n <namespace> <pod-name> -- \
  curl -sv http://localhost:<port><path>
```

**Common causes**:
- Application starts slowly — increase `initialDelaySeconds` or `failureThreshold`
- Wrong port or path in probe config
- Application health endpoint returns non-2xx under load — check app logs during the failure window
- Liveness probe too aggressive — if `periodSeconds` × `failureThreshold` is shorter than your app's GC pause or startup, it will restart healthy pods

---

## 7. Application-level errors

The pod is `Running` and `Ready` but the service returns errors (5xx, timeouts, wrong data).

**Stream live logs**:
```bash
kubectl logs -n <namespace> -l app=<label> -f --tail=50
# -l selects all pods matching the label — useful for multi-replica deployments
```

**Exec into the pod to test locally**:
```bash
kubectl exec -n <namespace> -it <pod-name> -- sh
# Then test the application directly:
curl -sv http://localhost:<port>/your/endpoint
```

**Check AWS API calls from the pod (IRSA)**:

If the application calls AWS services, verify the assumed role:
```bash
kubectl exec -n <namespace> <pod-name> -- \
  sh -c 'env | grep AWS'
# AWS_ROLE_ARN and AWS_WEB_IDENTITY_TOKEN_FILE must be present

kubectl exec -n <namespace> <pod-name> -- \
  aws sts get-caller-identity
```

If the role is not assumed, the pod's service account is missing the IRSA annotation — see [irsa-aws-access.md](./irsa-aws-access.md).

**Network connectivity from the pod** (e.g. to a database or external API):
```bash
kubectl exec -n <namespace> <pod-name> -- \
  nc -zvw5 <hostname> <port>
```

If this fails, see [Troubleshoot Network Connectivity](./troubleshoot-network-connectivity.md).

---

## 8. Pod stuck Terminating

Pod remains in `Terminating` for more than a few minutes.

**Check for a finalizer holding the pod**:
```bash
kubectl get pod <pod-name> -n <namespace> \
  -o jsonpath='{.metadata.finalizers}'
```

**Check for long-running processes ignoring SIGTERM**:

Kubernetes sends SIGTERM, waits `terminationGracePeriodSeconds` (default 30s), then sends SIGKILL. If the process does not handle SIGTERM, it will hold the pod for the full grace period. After that, a stuck `Terminating` pod usually means the kubelet cannot contact the node — check node health:
```bash
kubectl get nodes
kubectl describe node <node-name>
```

**Force delete (last resort — only if the node is confirmed dead)**:
```bash
kubectl delete pod <pod-name> -n <namespace> --force --grace-period=0
```

> Only use `--force` if you have confirmed the node is unreachable or the pod is from a failed node replacement. Force-deleting a pod on a live node can leave orphaned processes.

---

## General diagnostic commands

```bash
# All pods in your namespace with status
kubectl get pods -n <namespace> -o wide

# Events sorted by time (covers the last hour)
kubectl get events -n <namespace> --sort-by='.lastTimestamp' | tail -30

# Resource usage across all pods
kubectl top pods -n <namespace>

# Node conditions and pressure
kubectl describe nodes | grep -A5 Conditions

# Logs from all replicas of a deployment
kubectl logs -n <namespace> -l app=<label> --tail=20 --prefix
```

---

## References

- [How-To: Troubleshoot Network Connectivity](./troubleshoot-network-connectivity.md) — hop-by-hop network path debugging for ALB and NLB services
- [How-To: IRSA — AWS Access from Pods](./irsa-aws-access.md) — grant pods IAM permissions without stored credentials
- [How-To: Persistent Storage](./persistent-storage.md) — EBS AZ constraints, EFS, S3 Mountpoint
- [How-To: CI/CD with GitHub Actions](./cicd-github-actions.md) — JFrog imagePullSecrets setup
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
- [Kubernetes: Debugging Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Kubernetes: Pod Lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)
- [Kubernetes: Configure Liveness and Readiness Probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- [AWS: EKS — View Kubernetes resources](https://docs.aws.amazon.com/eks/latest/userguide/view-kubernetes-resources.html)
