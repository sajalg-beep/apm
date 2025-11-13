# GKE Quick Start - Deploy in 15 Minutes

Get your HA APM stack running on GKE quickly.

## Prerequisites

```bash
# Install required tools
gcloud components install kubectl

# Set up GCP project
gcloud config set project YOUR_PROJECT_ID
gcloud auth login
```

## One-Command Deployment

```bash
# Export configuration
export GCP_PROJECT_ID="your-project-id"
export GKE_REGION="us-central1"
export SIGNOZ_DOMAIN="signoz.yourdomain.com"

# Deploy everything
cd k8s && ./deploy-gke.sh
```

That's it! ☕ Go grab coffee while it deploys (~25-30 minutes).

## What Gets Created

### GKE Cluster
- **Name**: signoz-apm-cluster
- **Type**: Regional cluster
- **Nodes**: 3 x n2-standard-4 (auto-scaling to 10)
- **Features**: Auto-repair, auto-upgrade, monitoring

### Components (All HA)
- ✅ ClickHouse (3 replicas)
- ✅ Zookeeper (3 replicas)
- ✅ OTEL Collector (3+ replicas, auto-scaling)
- ✅ Query Service (2+ replicas, auto-scaling)
- ✅ Frontend (2+ replicas, auto-scaling)
- ✅ AlertManager (2 replicas)
- ✅ Sample Apps (3+ replicas each)

### Storage
- ClickHouse: 100GB SSD per replica (300GB total)
- Zookeeper: 10GB SSD per replica (30GB total)
- Total: ~330GB persistent storage

## Post-Deployment Steps

### 1. Check Status

```bash
# Quick status check
./manage-gke.sh status

# Watch pods starting
kubectl get pods -n signoz -w
```

### 2. Get Access Information

```bash
# Get Ingress IP
kubectl get ingress signoz-ingress -n signoz

# Get API Service IP
kubectl get svc api-service -n signoz
```

### 3. Configure DNS

```bash
# Get the IP address
INGRESS_IP=$(kubectl get ingress signoz-ingress -n signoz -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Add DNS A record
# signoz.yourdomain.com -> $INGRESS_IP
```

### 4. Wait for SSL Certificate

```bash
# Check certificate status (takes 5-10 minutes)
kubectl describe managedcertificate signoz-cert -n signoz

# Look for: "Status: Active"
```

### 5. Access SigNoz

```bash
# Once SSL is ready, open:
open https://signoz.yourdomain.com

# Or port-forward immediately:
./manage-gke.sh forward frontend
# Then open: http://localhost:3301
```

## Quick Commands

```bash
# View all pods
./manage-gke.sh pods

# View logs
./manage-gke.sh logs <pod-name>

# Scale a deployment
./manage-gke.sh scale otel-collector 5

# Restart a deployment
./manage-gke.sh restart query-service

# Check resource usage
./manage-gke.sh top

# View recent events
./manage-gke.sh events

# Port forward to service
./manage-gke.sh forward frontend
./manage-gke.sh forward query-service

# Create backup
./manage-gke.sh backup

# Delete everything
./manage-gke.sh delete
```

## Test Your Setup

### 1. Check Health

```bash
# All pods should be running
kubectl get pods -n signoz

# All services should have endpoints
kubectl get endpoints -n signoz
```

### 2. Send Test Traffic

```bash
# Get API service IP
API_IP=$(kubectl get svc api-service -n signoz -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test endpoints
curl http://$API_IP/health
curl http://$API_IP/users
```

### 3. View Traces in SigNoz

1. Open SigNoz UI: https://signoz.yourdomain.com
2. Go to **Services** → You should see `api-service` and `data-processor`
3. Go to **Traces** → You should see recent traces
4. Click on a trace to see distributed tracing

## Common Issues

### Issue: Pods stuck in Pending

**Solution**: Check node resources
```bash
kubectl describe nodes
kubectl top nodes

# May need to increase max nodes
gcloud container clusters update signoz-apm-cluster \
    --region=$GKE_REGION \
    --enable-autoscaling \
    --max-nodes=15
```

### Issue: ClickHouse not starting

**Solution**: Check Zookeeper first
```bash
# Zookeeper must be ready first
kubectl get pods -n signoz -l app=zookeeper

# Check Zookeeper logs
kubectl logs -n signoz zookeeper-0

# If issues, restart Zookeeper
kubectl delete pod zookeeper-0 -n signoz
```

### Issue: SSL certificate not provisioning

**Solution**: Verify DNS and wait
```bash
# Verify DNS is pointing to correct IP
nslookup signoz.yourdomain.com

# Check certificate status
kubectl describe managedcertificate signoz-cert -n signoz

# Can take up to 15 minutes
```

### Issue: Can't access ingress

**Solution**: Check firewall rules
```bash
# GCP may need firewall rule for load balancer
gcloud compute firewall-rules list

# Create if needed
gcloud compute firewall-rules create allow-health-checks \
    --allow tcp \
    --source-ranges 35.191.0.0/16,130.211.0.0/22 \
    --target-tags signoz
```

## Cost Estimate

**Monthly costs (us-central1):**
- Compute (3 nodes): ~$350/month
- Storage (330GB SSD): ~$60/month
- Load Balancer: ~$18/month
- Network egress: ~$50-100/month

**Total: ~$480-530/month**

### Cost Optimization

```bash
# Use preemptible nodes (80% cheaper)
gcloud container node-pools create preemptible-pool \
    --cluster=signoz-apm-cluster \
    --region=$GKE_REGION \
    --machine-type=n2-standard-4 \
    --preemptible \
    --num-nodes=2

# Can reduce to ~$150/month for compute
```

## Scaling

### Auto-Scaling (Configured by Default)

**Pod Autoscaling (HPA):**
- OTEL Collector: 3-10 pods
- Query Service: 2-6 pods
- Frontend: 2-5 pods
- API Service: 3-20 pods
- Data Processor: 2-10 pods

**Cluster Autoscaling:**
- Nodes: 3-10 nodes
- Triggers: CPU > 70%, Memory > 80%

### Manual Scaling

```bash
# Scale specific deployment
kubectl scale deployment otel-collector -n signoz --replicas=10

# Update HPA max
kubectl patch hpa otel-collector-hpa -n signoz \
    -p '{"spec":{"maxReplicas":15}}'

# Scale cluster nodes
gcloud container clusters update signoz-apm-cluster \
    --region=$GKE_REGION \
    --max-nodes=20
```

## Monitoring

### GCP Console

```bash
# Open GKE dashboard
open "https://console.cloud.google.com/kubernetes/workload?project=$GCP_PROJECT_ID"

# Open monitoring
open "https://console.cloud.google.com/monitoring?project=$GCP_PROJECT_ID"
```

### Command Line

```bash
# Resource usage
./manage-gke.sh top

# Pod status
./manage-gke.sh pods

# Recent events
./manage-gke.sh events

# Logs
./manage-gke.sh logs <pod-name>
```

## Backup

```bash
# Create backup (manual)
./manage-gke.sh backup

# Backups saved to: backups/<timestamp>/

# Schedule automated backups
kubectl apply -f - <<EOF
apiVersion: batch/v1
kind: CronJob
metadata:
  name: daily-backup
  namespace: signoz
spec:
  schedule: "0 2 * * *"  # 2 AM daily
  jobTemplate:
    spec:
      template:
        spec:
          containers:
            - name: backup
              image: google/cloud-sdk:alpine
              command: ["/bin/bash", "-c", "./manage-gke.sh backup"]
          restartPolicy: OnFailure
EOF
```

## Clean Up

```bash
# Delete all resources
./manage-gke.sh delete

# Delete cluster
gcloud container clusters delete signoz-apm-cluster \
    --region=$GKE_REGION \
    --quiet

# Delete static IP
gcloud compute addresses delete signoz-ip --global --quiet

# Delete images from GCR
gcloud container images delete gcr.io/$GCP_PROJECT_ID/api-service --quiet
gcloud container images delete gcr.io/$GCP_PROJECT_ID/data-processor --quiet
```

## Next Steps

1. ✅ Deploy to GKE (done!)
2. ⬜ Configure DNS → your-domain.com
3. ⬜ Wait for SSL certificate (5-10 min)
4. ⬜ Access SigNoz UI
5. ⬜ Instrument your applications
6. ⬜ Set up alerts (Slack/Email)
7. ⬜ Configure backup automation
8. ⬜ Create custom dashboards

## Get Help

```bash
# Show all available commands
./manage-gke.sh

# Check full documentation
cat GKE_DEPLOYMENT.md
```

## Resources

- Full Documentation: [GKE_DEPLOYMENT.md](GKE_DEPLOYMENT.md)
- Management Scripts: [manage-gke.sh](manage-gke.sh)
- Deployment Script: [deploy-gke.sh](deploy-gke.sh)
- Kubernetes Manifests: [k8s/base/](base/)

---

**🎉 You're all set! Happy monitoring!**
