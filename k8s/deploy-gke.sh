#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PROJECT_ID="${GCP_PROJECT_ID:-}"
CLUSTER_NAME="${GKE_CLUSTER_NAME:-signoz-apm-cluster}"
REGION="${GKE_REGION:-us-central1}"
ZONE="${GKE_ZONE:-us-central1-a}"
DOMAIN="${SIGNOZ_DOMAIN:-signoz.yourdomain.com}"

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."

    # Check if gcloud is installed
    if ! command -v gcloud &> /dev/null; then
        print_error "gcloud CLI is not installed. Please install it first."
        exit 1
    fi

    # Check if kubectl is installed
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed. Please install it first."
        exit 1
    fi

    # Check if project ID is set
    if [ -z "$PROJECT_ID" ]; then
        print_error "GCP_PROJECT_ID environment variable is not set."
        print_info "Please set it with: export GCP_PROJECT_ID=your-project-id"
        exit 1
    fi

    print_info "✓ All prerequisites satisfied"
}

# Function to create GKE cluster
create_cluster() {
    print_info "Creating GKE cluster: $CLUSTER_NAME..."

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
        --network=default \
        --subnetwork=default \
        --enable-stackdriver-kubernetes \
        --enable-cloud-logging \
        --enable-cloud-monitoring \
        --addons=HorizontalPodAutoscaling,HttpLoadBalancing,GcePersistentDiskCsiDriver \
        --workload-pool=$PROJECT_ID.svc.id.goog \
        --enable-shielded-nodes \
        --shielded-secure-boot \
        --shielded-integrity-monitoring \
        --maintenance-window-start=2023-01-01T00:00:00Z \
        --maintenance-window-duration=4h \
        --disk-type=pd-ssd \
        --disk-size=100 \
        --node-labels=workload=monitoring \
        --tags=signoz,monitoring

    print_info "✓ GKE cluster created successfully"
}

# Function to connect to cluster
connect_cluster() {
    print_info "Connecting to GKE cluster..."

    gcloud container clusters get-credentials $CLUSTER_NAME \
        --region=$REGION \
        --project=$PROJECT_ID

    print_info "✓ Connected to cluster"
}

# Function to create static IP
create_static_ip() {
    print_info "Creating static IP address..."

    if gcloud compute addresses describe signoz-ip --global --project=$PROJECT_ID &> /dev/null; then
        print_warning "Static IP 'signoz-ip' already exists"
    else
        gcloud compute addresses create signoz-ip \
            --global \
            --project=$PROJECT_ID

        IP_ADDRESS=$(gcloud compute addresses describe signoz-ip --global --project=$PROJECT_ID --format="value(address)")
        print_info "✓ Static IP created: $IP_ADDRESS"
        print_warning "Please configure DNS: $DOMAIN -> $IP_ADDRESS"
    fi
}

# Function to build and push Docker images
build_and_push_images() {
    print_info "Building and pushing Docker images to GCR..."

    # Configure Docker for GCR
    gcloud auth configure-docker gcr.io --quiet

    # Build and push API service
    print_info "Building api-service..."
    docker build -t gcr.io/$PROJECT_ID/api-service:latest ./services/api-service
    docker push gcr.io/$PROJECT_ID/api-service:latest

    # Build and push data processor
    print_info "Building data-processor..."
    docker build -t gcr.io/$PROJECT_ID/data-processor:latest ./services/data-processor
    docker push gcr.io/$PROJECT_ID/data-processor:latest

    print_info "✓ Docker images pushed to GCR"
}

# Function to update Kubernetes manifests
update_manifests() {
    print_info "Updating Kubernetes manifests..."

    # Update image references
    sed -i "s|gcr.io/YOUR_PROJECT_ID|gcr.io/$PROJECT_ID|g" k8s/base/10-sample-apps.yaml

    # Update domain
    sed -i "s|signoz.yourdomain.com|$DOMAIN|g" k8s/base/09-ingress.yaml

    print_info "✓ Manifests updated"
}

# Function to deploy to Kubernetes
deploy_to_k8s() {
    print_info "Deploying to Kubernetes..."

    # Apply manifests in order
    kubectl apply -f k8s/base/00-namespace.yaml
    kubectl apply -f k8s/base/02-rbac.yaml
    kubectl apply -f k8s/base/01-configmaps.yaml

    print_info "Waiting for namespace to be ready..."
    kubectl wait --for=condition=Active --timeout=60s namespace/signoz

    # Deploy Zookeeper
    print_info "Deploying Zookeeper..."
    kubectl apply -f k8s/base/03-zookeeper-statefulset.yaml
    kubectl rollout status statefulset/zookeeper -n signoz --timeout=5m

    # Deploy ClickHouse
    print_info "Deploying ClickHouse..."
    kubectl apply -f k8s/base/04-clickhouse-statefulset.yaml
    kubectl rollout status statefulset/clickhouse -n signoz --timeout=10m

    # Deploy OTEL Collector
    print_info "Deploying OpenTelemetry Collector..."
    kubectl apply -f k8s/base/05-otel-collector-deployment.yaml
    kubectl rollout status deployment/otel-collector -n signoz --timeout=5m

    # Deploy Query Service
    print_info "Deploying Query Service..."
    kubectl apply -f k8s/base/06-query-service-deployment.yaml
    kubectl rollout status deployment/query-service -n signoz --timeout=5m

    # Deploy Frontend
    print_info "Deploying Frontend..."
    kubectl apply -f k8s/base/07-frontend-deployment.yaml
    kubectl rollout status deployment/frontend -n signoz --timeout=5m

    # Deploy AlertManager
    print_info "Deploying AlertManager..."
    kubectl apply -f k8s/base/08-alertmanager-statefulset.yaml
    kubectl rollout status statefulset/alertmanager -n signoz --timeout=5m

    # Deploy Ingress
    print_info "Deploying Ingress..."
    kubectl apply -f k8s/base/09-ingress.yaml

    # Deploy sample applications
    print_info "Deploying sample applications..."
    kubectl apply -f k8s/base/10-sample-apps.yaml
    kubectl rollout status deployment/api-service -n signoz --timeout=5m
    kubectl rollout status deployment/data-processor -n signoz --timeout=5m

    print_info "✓ All components deployed successfully"
}

# Function to check deployment status
check_status() {
    print_info "Checking deployment status..."

    echo ""
    print_info "Pods status:"
    kubectl get pods -n signoz

    echo ""
    print_info "Services status:"
    kubectl get svc -n signoz

    echo ""
    print_info "Ingress status:"
    kubectl get ingress -n signoz

    echo ""
    print_info "PVC status:"
    kubectl get pvc -n signoz

    echo ""
    print_info "HPA status:"
    kubectl get hpa -n signoz
}

# Function to get access information
get_access_info() {
    print_info "Getting access information..."

    echo ""
    print_info "=== Access Information ==="

    # Get Ingress IP
    INGRESS_IP=$(kubectl get ingress signoz-ingress -n signoz -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "Pending...")
    print_info "Ingress IP: $INGRESS_IP"
    print_info "SigNoz UI: https://$DOMAIN"

    # Get API Service LoadBalancer IP
    API_LB=$(kubectl get svc api-service -n signoz -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "Pending...")
    print_info "API Service: http://$API_LB"

    echo ""
    print_warning "Note: It may take 5-10 minutes for the ingress and SSL certificate to be fully provisioned."
    print_warning "Monitor certificate status with: kubectl describe managedcertificate signoz-cert -n signoz"
}

# Function to setup monitoring
setup_monitoring() {
    print_info "Setting up GKE monitoring..."

    # Enable GKE monitoring
    gcloud container clusters update $CLUSTER_NAME \
        --region=$REGION \
        --project=$PROJECT_ID \
        --enable-cloud-monitoring \
        --enable-cloud-logging \
        --monitoring=SYSTEM,WORKLOAD \
        --logging=SYSTEM,WORKLOAD

    print_info "✓ GKE monitoring enabled"
}

# Main deployment function
main() {
    print_info "Starting SigNoz APM deployment to GKE..."
    print_info "Project: $PROJECT_ID"
    print_info "Cluster: $CLUSTER_NAME"
    print_info "Region: $REGION"
    print_info "Domain: $DOMAIN"
    echo ""

    # Check prerequisites
    check_prerequisites

    # Ask for confirmation
    read -p "Do you want to proceed with the deployment? (yes/no): " -r
    echo
    if [[ ! $REPLY =~ ^[Yy]es$ ]]; then
        print_warning "Deployment cancelled"
        exit 0
    fi

    # Create or connect to cluster
    if gcloud container clusters describe $CLUSTER_NAME --region=$REGION --project=$PROJECT_ID &> /dev/null; then
        print_info "Cluster already exists, connecting..."
        connect_cluster
    else
        create_cluster
        connect_cluster
    fi

    # Create static IP
    create_static_ip

    # Build and push images
    build_and_push_images

    # Update manifests
    update_manifests

    # Deploy to Kubernetes
    deploy_to_k8s

    # Setup monitoring
    setup_monitoring

    # Check status
    check_status

    # Get access information
    get_access_info

    echo ""
    print_info "========================================="
    print_info "🎉 Deployment completed successfully!"
    print_info "========================================="
    echo ""
    print_info "Next steps:"
    print_info "1. Configure DNS: $DOMAIN -> $INGRESS_IP"
    print_info "2. Wait for SSL certificate provisioning (5-10 minutes)"
    print_info "3. Access SigNoz UI at https://$DOMAIN"
    print_info "4. Configure alerting in AlertManager"
    echo ""
}

# Run main function
main "$@"
