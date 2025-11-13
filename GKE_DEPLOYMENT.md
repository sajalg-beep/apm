# GKE Deployment Guide - High Availability APM with SigNoz

This guide covers deploying the SigNoz APM solution on Google Kubernetes Engine (GKE) with high availability configuration.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Architecture Overview](#architecture-overview)
- [Quick Deployment](#quick-deployment)
- [Manual Deployment](#manual-deployment)
- [Configuration](#configuration)
- [High Availability Features](#high-availability-features)
- [Scaling](#scaling)
- [Monitoring](#monitoring)
- [Backup and Restore](#backup-and-restore)
- [Troubleshooting](#troubleshooting)
- [Cost Optimization](#cost-optimization)

## Prerequisites

### Required Tools

- `gcloud` CLI (Google Cloud SDK)
- `kubectl` CLI
- `docker` CLI
- GCP account with billing enabled
- Domain name for SSL (optional but recommended)

### GCP Permissions

Your GCP account needs the following roles:
- Kubernetes Engine Admin
- Compute Admin
- Service Account Admin
- Storage Admin

### Install Tools

```bash
# Install gcloud CLI
curl https://sdk.cloud.google.com | bash
exec -l $SHELL

# Install kubectl
gcloud components install kubectl

# Initialize gcloud
gcloud init
```

## Architecture Overview

### HA Configuration

**Component Redundancy:**
- **ClickHouse**: 3 replicas with Zookeeper coordination
- **Zookeeper**: 3 replicas for consensus
- **OTEL Collector**: 3-10 replicas with auto-scaling
- **Query Service**: 2-6 replicas with auto-scaling
- **Frontend**: 2-5 replicas with auto-scaling
- **AlertManager**: 2 replicas with clustering

**Infrastructure:**
- **Node Pool**: 3-10 nodes (n2-standard-4)
- **Storage**: GCE persistent disks (pd-ssd for ClickHouse)
- **Load Balancer**: Google Cloud Load Balancer
- **Auto-scaling**: HPA and cluster autoscaling enabled

### Resource Requirements

**Minimum (3 nodes):**
- Node Type: n2-standard-4 (4 vCPUs, 16GB RAM)
- Total: 12 vCPUs, 48GB RAM
- Storage: 330GB SSD

**Recommended (5 nodes):**
- Node Type: n2-standard-4 (4 vCPUs, 16GB RAM)
- Total: 20 vCPUs, 80GB RAM
- Storage: 550GB SSD

## Quick Deployment

### Automated Deployment

```bash
# Set environment variables
export GCP_PROJECT_ID="your-project-id"
export GKE_CLUSTER_NAME="signoz-apm-cluster"
export GKE_REGION="us-central1"
export GKE_ZONE="us-central1-a"
export SIGNOZ_DOMAIN="signoz.yourdomain.com"

# Run deployment script
cd k8s
./deploy-gke.sh
```

The script will:
1. Create GKE cluster with HA configuration
2. Build and push Docker images to GCR
3. Create static IP address
4. Deploy all components in correct order
5. Configure monitoring and logging
6. Display access information

### Deployment Time

- Cluster creation: ~5-10 minutes
- Image build/push: ~5-10 minutes
- Component deployment: ~10-15 minutes
- SSL certificate provisioning: ~5-10 minutes

**Total: 25-45 minutes**

## Manual Deployment

### Step 1: Create GKE Cluster

```bash
# Set variables
PROJECT_ID="your-project-id"
CLUSTER_NAME="signoz-apm-cluster"
REGION="us-central1"
ZONE="us-central1-a"

# Create cluster
gcloud container clusters create $CLUSTER_NAME \
    --project=$PROJECT_ID \
    --region=$REGION \
    --node-locations=$ZONE \
    --machine-type=n2-standard-4 \
    --num-nodes=3 \
    --min-nodes=3 \
    --max-nodes=10 \
    --enable-autoscaling \
    --enable-autorepair \
    --enable-autoupgrade \
    --enable-ip-alias \
    --enable-stackdriver-kubernetes \
    --enable-cloud-logging \
    --enable-cloud-monitoring \
    --addons=HorizontalPodAutoscaling,HttpLoadBalancing \
    --workload-pool=$PROJECT_ID.svc.id.goog \
    --enable-shielded-nodes \
    --disk-type=pd-ssd \
    --disk-size=100
```

### Step 2: Connect to Cluster

```bash
gcloud container clusters get-credentials $CLUSTER_NAME \
    --region=$REGION \
    --project=$PROJECT_ID
```

### Step 3: Create Static IP

```bash
# Create global static IP
gcloud compute addresses create signoz-ip \
    --global \
    --project=$PROJECT_ID

# Get IP address
gcloud compute addresses describe signoz-ip \
    --global \
    --project=$PROJECT_ID \
    --format="value(address)"
```

### Step 4: Build and Push Images

```bash
# Configure Docker for GCR
gcloud auth configure-docker gcr.io

# Build and push images
docker build -t gcr.io/$PROJECT_ID/api-service:latest ./services/api-service
docker push gcr.io/$PROJECT_ID/api-service:latest

docker build -t gcr.io/$PROJECT_ID/data-processor:latest ./services/data-processor
docker push gcr.io/$PROJECT_ID/data-processor:latest
```

### Step 5: Update Manifests

```bash
# Update image references
sed -i "s|gcr.io/YOUR_PROJECT_ID|gcr.io/$PROJECT_ID|g" k8s/base/10-sample-apps.yaml

# Update domain
sed -i "s|signoz.yourdomain.com|your-domain.com|g" k8s/base/09-ingress.yaml
```

### Step 6: Deploy Components

```bash
# Deploy in order
kubectl apply -f k8s/base/00-namespace.yaml
kubectl apply -f k8s/base/02-rbac.yaml
kubectl apply -f k8s/base/01-configmaps.yaml

# Deploy Zookeeper
kubectl apply -f k8s/base/03-zookeeper-statefulset.yaml
kubectl rollout status statefulset/zookeeper -n signoz --timeout=10m

# Deploy ClickHouse
kubectl apply -f k8s/base/04-clickhouse-statefulset.yaml
kubectl rollout status statefulset/clickhouse -n signoz --timeout=10m

# Deploy OTEL Collector
kubectl apply -f k8s/base/05-otel-collector-deployment.yaml
kubectl rollout status deployment/otel-collector -n signoz --timeout=5m

# Deploy Query Service
kubectl apply -f k8s/base/06-query-service-deployment.yaml
kubectl rollout status deployment/query-service -n signoz --timeout=5m

# Deploy Frontend
kubectl apply -f k8s/base/07-frontend-deployment.yaml
kubectl rollout status deployment/frontend -n signoz --timeout=5m

# Deploy AlertManager
kubectl apply -f k8s/base/08-alertmanager-statefulset.yaml
kubectl rollout status statefulset/alertmanager -n signoz --timeout=5m

# Deploy Ingress
kubectl apply -f k8s/base/09-ingress.yaml

# Deploy sample applications
kubectl apply -f k8s/base/10-sample-apps.yaml
```

### Step 7: Configure DNS

```bash
# Get ingress IP
kubectl get ingress signoz-ingress -n signoz -o jsonpath='{.status.loadBalancer.ingress[0].ip}'

# Configure DNS A record
# signoz.yourdomain.com -> <INGRESS_IP>
```

## Configuration

### Environment Variables

Create `.env` file:

```bash
# GCP Configuration
export GCP_PROJECT_ID="your-project-id"
export GKE_CLUSTER_NAME="signoz-apm-cluster"
export GKE_REGION="us-central1"
export GKE_ZONE="us-central1-a"

# Domain Configuration
export SIGNOZ_DOMAIN="signoz.yourdomain.com"

# Resource Configuration
export NODE_MACHINE_TYPE="n2-standard-4"
export MIN_NODES=3
export MAX_NODES=10

# Storage Configuration
export CLICKHOUSE_STORAGE="100Gi"
export ZOOKEEPER_STORAGE="10Gi"
```

### Storage Classes

**Available storage classes in GKE:**
- `pd-standard`: Standard persistent disk (HDD)
- `pd-ssd`: SSD persistent disk (recommended for ClickHouse)
- `pd-balanced`: Balanced persistent disk

**Modify storage in manifests:**

```yaml
volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      storageClassName: pd-ssd  # Change this
      resources:
        requests:
          storage: 100Gi  # Change this
```

### Resource Limits

Adjust resource limits based on load:

```yaml
resources:
  requests:
    memory: "4Gi"
    cpu: "1000m"
  limits:
    memory: "8Gi"
    cpu: "2000m"
```

## High Availability Features

### Pod Anti-Affinity

Ensures pods are distributed across nodes:

```yaml
affinity:
  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchExpressions:
            - key: app
              operator: In
              values:
                - clickhouse
        topologyKey: kubernetes.io/hostname
```

### Pod Disruption Budgets

Prevents too many pods from being down simultaneously:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: clickhouse-pdb
spec:
  maxUnavailable: 1  # Only 1 pod can be unavailable
  selector:
    matchLabels:
      app: clickhouse
```

### Health Checks

Liveness and readiness probes:

```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 8080
  initialDelaySeconds: 30
  periodSeconds: 10

readinessProbe:
  httpGet:
    path: /health
    port: 8080
  initialDelaySeconds: 10
  periodSeconds: 5
```

### Data Replication

**ClickHouse Replication:**
- 3 replicas with Zookeeper coordination
- Automatic failover
- Data synchronized across replicas

**Zookeeper Quorum:**
- 3 nodes for consensus
- Tolerates 1 node failure

## Scaling

### Horizontal Pod Autoscaling

Auto-scale based on CPU and memory:

```bash
# Check HPA status
kubectl get hpa -n signoz

# Manually scale
kubectl scale deployment otel-collector -n signoz --replicas=5

# Update HPA limits
kubectl patch hpa otel-collector-hpa -n signoz -p '{"spec":{"maxReplicas":15}}'
```

### Cluster Autoscaling

GKE automatically adds/removes nodes:

```bash
# Check node pool
gcloud container node-pools describe default-pool \
    --cluster=$CLUSTER_NAME \
    --region=$REGION

# Update autoscaling
gcloud container clusters update $CLUSTER_NAME \
    --region=$REGION \
    --enable-autoscaling \
    --min-nodes=3 \
    --max-nodes=20
```

### Vertical Pod Autoscaling

Adjust resource requests/limits:

```bash
# Enable VPA
kubectl apply -f https://github.com/kubernetes/autoscaler/releases/download/vertical-pod-autoscaler-0.13.0/vpa.yaml

# Create VPA for deployment
kubectl apply -f - <<EOF
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: otel-collector-vpa
  namespace: signoz
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: otel-collector
  updatePolicy:
    updateMode: "Auto"
EOF
```

## Monitoring

### GKE Monitoring

```bash
# View metrics in GCP Console
open "https://console.cloud.google.com/monitoring?project=$PROJECT_ID"

# Enable workload monitoring
gcloud container clusters update $CLUSTER_NAME \
    --region=$REGION \
    --enable-cloud-monitoring \
    --monitoring=SYSTEM,WORKLOAD
```

### Check Resource Usage

```bash
# Using management script
./manage-gke.sh top

# Or directly
kubectl top nodes
kubectl top pods -n signoz
```

### View Logs

```bash
# Using management script
./manage-gke.sh logs <pod-name>

# View in GCP Console
open "https://console.cloud.google.com/logs?project=$PROJECT_ID"

# Stream logs
kubectl logs -f -n signoz deployment/query-service
```

## Backup and Restore

### Automated Backup

```bash
# Create backup
./manage-gke.sh backup

# Backups are stored in: backups/<timestamp>/
```

### Manual Backup

```bash
# Backup ClickHouse data
kubectl exec -n signoz clickhouse-0 -- \
    clickhouse-client --query \
    "BACKUP DATABASE signoz_traces TO Disk('backups', 'traces.zip')"

# Backup configurations
kubectl get configmap -n signoz -o yaml > configmaps-backup.yaml
kubectl get secret -n signoz -o yaml > secrets-backup.yaml
```

### Restore

```bash
# Restore ClickHouse data
kubectl exec -n signoz clickhouse-0 -- \
    clickhouse-client --query \
    "RESTORE DATABASE signoz_traces FROM Disk('backups', 'traces.zip')"

# Restore configurations
kubectl apply -f configmaps-backup.yaml
kubectl apply -f secrets-backup.yaml
```

### Disaster Recovery

**Backup Strategy:**
1. **Daily**: Full ClickHouse backup
2. **Hourly**: Incremental backups
3. **Real-time**: Configuration backups to Git

**Create scheduled backup job:**

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: clickhouse-backup
  namespace: signoz
spec:
  schedule: "0 2 * * *"  # Daily at 2 AM
  jobTemplate:
    spec:
      template:
        spec:
          containers:
            - name: backup
              image: google/cloud-sdk:alpine
              command:
                - /bin/bash
                - -c
                - |
                  kubectl exec clickhouse-0 -- clickhouse-client --query "BACKUP DATABASE signoz_traces TO Disk('backups', 'daily-$(date +%Y%m%d).zip')"
          restartPolicy: OnFailure
```

## Troubleshooting

### Common Issues

#### 1. Pods Not Starting

```bash
# Check pod status
kubectl get pods -n signoz

# Describe pod
kubectl describe pod <pod-name> -n signoz

# Check events
kubectl get events -n signoz --sort-by=.lastTimestamp
```

#### 2. ClickHouse Not Connecting

```bash
# Check ClickHouse logs
./manage-gke.sh logs clickhouse-0

# Test connectivity
kubectl exec -n signoz clickhouse-0 -- clickhouse-client --query "SELECT 1"

# Check Zookeeper
kubectl exec -n signoz zookeeper-0 -- zkCli.sh ls /
```

#### 3. OTEL Collector Issues

```bash
# Check collector logs
./manage-gke.sh logs <otel-collector-pod>

# Test OTLP endpoint
kubectl exec -n signoz <otel-collector-pod> -- \
    curl -v http://localhost:13133
```

#### 4. Ingress Not Working

```bash
# Check ingress status
kubectl describe ingress signoz-ingress -n signoz

# Check certificate status
kubectl describe managedcertificate signoz-cert -n signoz

# Check backend services
kubectl get backendconfig -n signoz
```

### Debug Commands

```bash
# Get all resources
kubectl get all -n signoz

# Check resource quotas
kubectl describe resourcequota -n signoz

# Check network policies
kubectl get networkpolicy -n signoz

# Port forward for debugging
./manage-gke.sh forward frontend  # Access UI locally
```

### Performance Issues

```bash
# Check resource usage
kubectl top pods -n signoz --sort-by=memory

# Check HPA scaling
kubectl get hpa -n signoz

# Check PVC usage
kubectl exec -n signoz clickhouse-0 -- df -h /var/lib/clickhouse
```

## Cost Optimization

### Cost Breakdown

**Estimated monthly costs (us-central1):**
- **Compute**: 3 x n2-standard-4 nodes = ~$350/month
- **Storage**: 330GB SSD = ~$60/month
- **Load Balancer**: ~$18/month
- **Network egress**: Variable (~$50-200/month)

**Total: ~$480-630/month**

### Optimization Tips

#### 1. Use Preemptible Nodes

```bash
# Create preemptible node pool
gcloud container node-pools create preemptible-pool \
    --cluster=$CLUSTER_NAME \
    --region=$REGION \
    --machine-type=n2-standard-4 \
    --num-nodes=2 \
    --preemptible \
    --enable-autoscaling \
    --min-nodes=0 \
    --max-nodes=5

# Can save up to 80% on compute costs
```

#### 2. Optimize Storage

```bash
# Use pd-balanced instead of pd-ssd
# Saves ~30% on storage costs

# Reduce storage size if possible
# Monitor usage: kubectl exec -n signoz clickhouse-0 -- df -h
```

#### 3. Use Spot VMs

```bash
# Create spot VM node pool (preemptible replacement)
gcloud container node-pools create spot-pool \
    --cluster=$CLUSTER_NAME \
    --region=$REGION \
    --machine-type=n2-standard-4 \
    --num-nodes=2 \
    --spot \
    --enable-autoscaling \
    --min-nodes=0 \
    --max-nodes=5
```

#### 4. Configure Data Retention

```sql
-- Reduce retention to 15 days (default 30)
ALTER TABLE signoz_traces.signoz_index_v2
MODIFY TTL toDateTime(timestamp) + INTERVAL 15 DAY;

ALTER TABLE signoz_metrics.time_series_v2
MODIFY TTL toDateTime(timestamp) + INTERVAL 15 DAY;
```

#### 5. Use Regional Instead of Multi-Regional

```bash
# Use regional cluster (not zonal)
# More cost-effective than multi-regional
# Still provides HA within region
```

### Monitoring Costs

```bash
# Check GKE costs
open "https://console.cloud.google.com/billing/reports?project=$PROJECT_ID"

# Export billing data
gcloud beta billing export bigquery enable \
    --billing-account=$BILLING_ACCOUNT_ID \
    --dataset-id=billing_export
```

## Management Scripts

### Available Commands

```bash
# Show status
./manage-gke.sh status

# List pods
./manage-gke.sh pods

# View logs
./manage-gke.sh logs <pod-name>

# Scale deployment
./manage-gke.sh scale otel-collector 5

# Restart deployment
./manage-gke.sh restart query-service

# Backup data
./manage-gke.sh backup

# Port forward
./manage-gke.sh forward frontend

# Show resource usage
./manage-gke.sh top

# View events
./manage-gke.sh events

# Cleanup failed pods
./manage-gke.sh cleanup
```

## Access Information

### After Deployment

**URLs:**
- SigNoz UI: https://signoz.yourdomain.com
- Query Service API: https://signoz.yourdomain.com/api
- AlertManager: https://signoz.yourdomain.com/alertmanager

**Internal Services:**
- OTEL Collector (gRPC): otel-collector.signoz.svc.cluster.local:4317
- OTEL Collector (HTTP): otel-collector.signoz.svc.cluster.local:4318
- ClickHouse: clickhouse.signoz.svc.cluster.local:9000

### Configure Applications

```yaml
env:
  - name: OTEL_EXPORTER_OTLP_ENDPOINT
    value: "http://otel-collector.signoz.svc.cluster.local:4318"
  - name: OTEL_SERVICE_NAME
    value: "your-service-name"
```

## Security Best Practices

1. **Enable Workload Identity**: Use GCP service accounts
2. **Network Policies**: Restrict traffic between pods
3. **RBAC**: Limit service account permissions
4. **Secrets Management**: Use Google Secret Manager
5. **Private Cluster**: Enable private nodes
6. **Binary Authorization**: Verify container images
7. **Pod Security Policies**: Enforce security standards

## Next Steps

1. ✅ Deploy to GKE
2. ⬜ Configure DNS and SSL
3. ⬜ Set up alerting (email/Slack)
4. ⬜ Configure backup automation
5. ⬜ Instrument your applications
6. ⬜ Create custom dashboards
7. ⬜ Set up CI/CD pipelines
8. ⬜ Configure disaster recovery

## Support

- [SigNoz Documentation](https://signoz.io/docs/)
- [GKE Documentation](https://cloud.google.com/kubernetes-engine/docs)
- [OpenTelemetry Documentation](https://opentelemetry.io/docs/)

---

**Congratulations! You now have a production-grade HA APM system running on GKE! 🎉**
