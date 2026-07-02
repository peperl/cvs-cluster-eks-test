# How-To: Deploy Your First Application to EKS

## Overview

This guide walks through deploying a simple containerized application to your cvs EKS cluster, including creating a deployment, exposing it as a service, and configuring ingress for network access.

## Prerequisites

- kubectl access configured (see [How-To: Set Up kubectl Access](./setup-cluster-access.md))
- Network access to cvs networks
- Developer access to the target AWS account
- Familiarity with Kubernetes concepts (pods, services, ingresses)

## Important: Namespace Usage Guidelines

Per CIS and cvs EKS Hardening Standards:

- **DO NOT use the `default` namespace** - This is prohibited for application deployments
- **System namespaces are read-only** - `kube-system` and `kube-public` are available for discovery and debugging only
- **Use dedicated namespaces** - Deploy applications to the `app` namespace (or other custom namespaces provisioned for your team)

## Step 1: Set Your Working Namespace

All subsequent commands will operate in the `app` namespace:

```bash
kubectl config set-context --current --namespace=app
```

Verify the namespace switch:

```bash
kubectl config get-contexts
```

## Step 2: Create Application Manifest

Create a file named `hello-world.yaml` with the following content. This deploys a simple HTTP echo server with ingress and storage.

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: http-echo-deployment
  namespace: app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: http-echo
  template:
    metadata:
      labels:
        app: http-echo
    spec:
      containers:
      - name: http-echo
        # NOTE: In production, pull images from cvs JFrog Artifactory
        # See: How-To: Configure JFrog Artifactory Image Pull
        image: hashicorp/http-echo
        ports:
        - containerPort: 5678
        args:
        - "-text=Hello World from cvs EKS"
      # Uncomment when using JFrog Artifactory images:
      # imagePullSecrets:
      # - name: privatecred

---
apiVersion: v1
kind: Service
metadata:
  name: http-echo-service
  namespace: app
spec:
  selector:
    app: http-echo
  ports:
  - protocol: TCP
    port: 8080           # Service port
    targetPort: 5678     # Container port
  type: ClusterIP

---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: http-echo-ingress
  namespace: app
  annotations:
    # AWS Load Balancer Controller annotations
    alb.ingress.kubernetes.io/load-balancer-name: 'http-echo-demo'
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/scheme: internal
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP": 80}]'
    # For HTTPS, import ACM certificate and configure:
    # alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}, {"HTTP":80}]'
    # alb.ingress.kubernetes.io/certificate-arn: "arn:aws:acm:us-east-1:123456789012:certificate/abc-123"
    alb.ingress.kubernetes.io/healthcheck-protocol: HTTP
    alb.ingress.kubernetes.io/healthcheck-port: traffic-port
    alb.ingress.kubernetes.io/healthcheck-path: /
spec:
  ingressClassName: "alb"
  rules:
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: http-echo-service
            port:
              number: 8080

---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: ebs-claim
  namespace: app
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: cvs-gp3-encrypted
  resources:
    requests:
      storage: 4Gi

---
apiVersion: v1
kind: Pod
metadata:
  name: storage-test
  namespace: app
spec:
  containers:
  - name: storage-test
    image: centos
    command: ["/bin/sh"]
    args:
    - "-c"
    - "while true; do echo $(date) >> /data/hello-world.txt; sleep 5; done"
    volumeMounts:
    - name: persistent-storage
      mountPath: /data
  volumes:
  - name: persistent-storage
    persistentVolumeClaim:
      claimName: ebs-claim
```

## Step 3: Deploy the Application

Apply the manifest to your cluster:

```bash
kubectl apply -f hello-world.yaml
```

**Expected output**:
```
deployment.apps/http-echo-deployment created
service/http-echo-service created
ingress.networking.k8s.io/http-echo-ingress created
persistentvolumeclaim/ebs-claim created
pod/storage-test created
```

## Step 4: Verify Deployment

### Check Pod Status

```bash
kubectl get pods
```

**Expected output**:
```
NAME                                   READY   STATUS    RESTARTS   AGE
http-echo-deployment-566bdf6775-kfg5l  1/1     Running   0          18s
http-echo-deployment-566bdf6775-kfkxz  1/1     Running   0          18s
http-echo-deployment-566bdf6775-x4frc  1/1     Running   0          18s
storage-test                           1/1     Running   0          18s
```

**Wait for all pods to reach `Running` status**. If pods are stuck in `Pending` or `ContainerCreating`, use:

```bash
kubectl describe pod <pod-name>
```

### Check Service

```bash
kubectl get svc
```

**Expected output**:
```
NAME                TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)    AGE
http-echo-service   ClusterIP   172.20.175.251  <none>        8080/TCP   61m
```

### Check Ingress

```bash
kubectl get ingress
```

**Expected output**:
```
NAME                 CLASS   HOSTS   ADDRESS                                              PORTS   AGE
http-echo-ingress    alb     *       internal-http-echo-demo-1128916993.us-east-1.elb... 80      61m
```

**Note**: It may take 2-3 minutes for the ALB to provision and the ADDRESS field to populate.

### Describe Ingress for Details

```bash
kubectl describe ingress http-echo-ingress
```

Look for the `Address` field containing the ALB DNS name.

## Step 5: Test the Application

### Test from cvs Network

The ingress is configured as `internal`, so it's only accessible from cvs networks.

```bash
# Replace with your actual ALB address from kubectl get ingress
curl -kL http://internal-http-echo-demo-1128916993.us-east-1.elb.amazonaws.com/
```

**Expected output**:
```
Hello World from cvs EKS
```

### Test Storage Persistence

```bash
# Check the log file being written to persistent storage
kubectl exec -it storage-test -- cat /data/hello-world.txt
```

**Expected output**:
```
Mon Dec 10 20:15:23 UTC 2024
Mon Dec 10 20:15:28 UTC 2024
Mon Dec 10 20:15:33 UTC 2024
...
```

### Verify Persistent Volume

```bash
kubectl get pvc
```

**Expected output**:
```
NAME        STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS             AGE
ebs-claim   Bound    pvc-abc123def-4567-8910-abcd-ef1234567890  4Gi        RWO            cvs-gp3-encrypted     5m
```

## Step 6: Clean Up Resources

When finished testing, delete all resources:

```bash
kubectl delete -f hello-world.yaml
```

**Expected output**:
```
deployment.apps "http-echo-deployment" deleted
service "http-echo-service" deleted
ingress.networking.k8s.io "http-echo-ingress" deleted
persistentvolumeclaim "ebs-claim" deleted
pod "storage-test" deleted
```

Verify cleanup:

```bash
kubectl get all
```

**Expected output**:
```
No resources found in app namespace.
```

## Understanding the Components

### Deployment

- **Replicas**: 3 pods for high availability
- **Image**: Using public HashiCorp image (replace with JFrog Artifactory images in production)
- **Labels**: Used by Service selector to route traffic

### Service

- **Type: ClusterIP**: Internal cluster networking only
- **Port 8080**: Service port exposed within cluster
- **TargetPort 5678**: Container port where application listens

### Ingress

- **IngressClass: alb**: Uses AWS Load Balancer Controller
- **Scheme: internal**: ALB only accessible from cvs networks
- **Target-type: ip**: Direct pod IP routing (recommended for EKS)
- **HealthCheck**: HTTP check on traffic-port

### PersistentVolumeClaim

- **StorageClass: cvs-gp3-encrypted**: Standard encrypted EBS volumes
- **AccessMode: ReadWriteOnce**: Single node mounting
- **Capacity: 4Gi**: Volume size

## Common Ingress Annotations

### HTTPS with ACM Certificate

```yaml
annotations:
  alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}, {"HTTP":80}]'
  alb.ingress.kubernetes.io/certificate-arn: "arn:aws:acm:us-east-1:123456789012:certificate/abc-123"
  alb.ingress.kubernetes.io/ssl-redirect: '443'
```

### Custom Health Check

```yaml
annotations:
  alb.ingress.kubernetes.io/healthcheck-path: /health
  alb.ingress.kubernetes.io/healthcheck-interval-seconds: '15'
  alb.ingress.kubernetes.io/healthcheck-timeout-seconds: '5'
  alb.ingress.kubernetes.io/healthy-threshold-count: '2'
  alb.ingress.kubernetes.io/unhealthy-threshold-count: '2'
```

### External DNS Integration

The external-dns controller can automatically create Route53 DNS records:

```yaml
annotations:
  external-dns.alpha.kubernetes.io/hostname: myapp.ent.cvs.com
```

**Note**: DNS records are created in `tec-cpe-shs-prd` account in N1 hosted zones (com, ent, man, pdt, rnd).

## Troubleshooting

### Pods Stuck in Pending

**Check events**:
```bash
kubectl describe pod <pod-name>
```

**Common causes**:
- Insufficient node capacity (cluster autoscaler will provision new nodes)
- Resource requests exceed available capacity
- ImagePullBackOff (check image name and imagePullSecrets)

### Ingress Not Creating ALB

**Check ingress controller logs**:
```bash
kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
```

**Common causes**:
- Invalid annotations
- Missing subnet tags for ALB placement
- IAM role permissions issues

### Cannot Access Application via ALB

**Verify security groups**:
- ALB security group allows inbound traffic on port 80/443
- Node security group allows inbound from ALB security group

**Verify target health**:
```bash
aws elbv2 describe-target-health --target-group-arn <target-group-arn>
```

## Next Steps

- [How-To: Expose Services with ALB, NLB, ACM and DNS](./expose-services-with-alb.md) — TLS, external-dns, NLB LoadBalancer Services
- [Explanation: Network Topology](../explanation/network-topology.md) — understand the full traffic path, including the tec-sec-sec-prd account for external services
- [How-To: Set Up GitHub Actions CI/CD Pipeline](./cicd-github-actions.md)
- [How-To: Configure IRSA for AWS Resource Access](./irsa-aws-access.md)

## Related Documentation

- [Demo App Manifests](../../demo-app/manifest/) — working Deployment, Service, and Ingress examples
- [LBC: Ingress annotations](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/)
- [AWS: EKS — ALB Ingress getting started](https://docs.aws.amazon.com/eks/latest/userguide/alb-ingress.html)
- [Kubernetes: Ingress concepts](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [KEDB](https://github.com/cvs/terraform-cvs-KEDB) — community-maintained catalogue of known errors and resolutions
