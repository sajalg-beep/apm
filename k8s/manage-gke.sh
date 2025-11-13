#!/bin/bash

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_header() { echo -e "${BLUE}=== $1 ===${NC}"; }

PROJECT_ID="${GCP_PROJECT_ID:-}"
CLUSTER_NAME="${GKE_CLUSTER_NAME:-signoz-apm-cluster}"
REGION="${GKE_REGION:-us-central1}"

# Show usage
usage() {
    cat << EOF
Usage: $0 <command>

Commands:
    status          - Show deployment status
    pods            - List all pods
    logs <pod>      - Show logs for a pod
    scale <name> <replicas> - Scale deployment
    restart <name>  - Restart deployment
    backup          - Backup ClickHouse data
    restore <file>  - Restore ClickHouse data
    delete          - Delete all resources
    upgrade         - Upgrade components
    dashboard       - Open Kubernetes dashboard
    forward <svc>   - Port forward to service
    describe <res>  - Describe resource
    exec <pod>      - Execute shell in pod
    top             - Show resource usage
    events          - Show cluster events
    cleanup         - Clean up failed pods

Examples:
    $0 status
    $0 scale otel-collector 5
    $0 logs query-service-abc123
    $0 forward frontend

EOF
}

# Connect to cluster
connect() {
    if [ -z "$PROJECT_ID" ]; then
        print_error "GCP_PROJECT_ID not set"
        exit 1
    fi

    gcloud container clusters get-credentials $CLUSTER_NAME \
        --region=$REGION \
        --project=$PROJECT_ID &> /dev/null
}

# Show deployment status
cmd_status() {
    print_header "Deployment Status"
    connect

    echo ""
    print_info "Namespaces:"
    kubectl get ns | grep signoz

    echo ""
    print_info "Pods:"
    kubectl get pods -n signoz -o wide

    echo ""
    print_info "Services:"
    kubectl get svc -n signoz

    echo ""
    print_info "Ingress:"
    kubectl get ingress -n signoz

    echo ""
    print_info "StatefulSets:"
    kubectl get statefulsets -n signoz

    echo ""
    print_info "Deployments:"
    kubectl get deployments -n signoz

    echo ""
    print_info "HPA:"
    kubectl get hpa -n signoz

    echo ""
    print_info "PVC:"
    kubectl get pvc -n signoz

    echo ""
    print_info "Storage usage:"
    kubectl get pvc -n signoz -o custom-columns=NAME:.metadata.name,SIZE:.spec.resources.requests.storage,USED:.status.capacity.storage
}

# List pods
cmd_pods() {
    connect
    print_header "Pods in signoz namespace"
    kubectl get pods -n signoz -o wide --sort-by=.status.startTime
}

# Show logs
cmd_logs() {
    if [ -z "$1" ]; then
        print_error "Pod name required"
        echo "Usage: $0 logs <pod-name>"
        exit 1
    fi

    connect
    print_info "Showing logs for $1..."
    kubectl logs -n signoz "$1" --tail=100 -f
}

# Scale deployment
cmd_scale() {
    if [ -z "$1" ] || [ -z "$2" ]; then
        print_error "Deployment name and replica count required"
        echo "Usage: $0 scale <deployment-name> <replicas>"
        exit 1
    fi

    connect
    print_info "Scaling $1 to $2 replicas..."
    kubectl scale deployment "$1" -n signoz --replicas="$2"
    print_info "✓ Scaled successfully"
}

# Restart deployment
cmd_restart() {
    if [ -z "$1" ]; then
        print_error "Deployment name required"
        echo "Usage: $0 restart <deployment-name>"
        exit 1
    fi

    connect
    print_info "Restarting $1..."
    kubectl rollout restart deployment "$1" -n signoz
    kubectl rollout status deployment "$1" -n signoz
    print_info "✓ Restarted successfully"
}

# Backup ClickHouse
cmd_backup() {
    connect
    print_header "Backing up ClickHouse data"

    BACKUP_DIR="backups/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_DIR"

    print_info "Creating backup in $BACKUP_DIR..."

    # Backup each ClickHouse pod
    for pod in $(kubectl get pods -n signoz -l app=clickhouse -o name); do
        pod_name=${pod#pod/}
        print_info "Backing up $pod_name..."

        kubectl exec -n signoz "$pod_name" -- clickhouse-client --query "BACKUP DATABASE signoz_traces TO Disk('backups', 'traces_backup.zip')" || true
        kubectl exec -n signoz "$pod_name" -- clickhouse-client --query "BACKUP DATABASE signoz_metrics TO Disk('backups', 'metrics_backup.zip')" || true
        kubectl exec -n signoz "$pod_name" -- clickhouse-client --query "BACKUP DATABASE signoz_logs TO Disk('backups', 'logs_backup.zip')" || true
    done

    # Backup configurations
    kubectl get configmap -n signoz -o yaml > "$BACKUP_DIR/configmaps.yaml"
    kubectl get secret -n signoz -o yaml > "$BACKUP_DIR/secrets.yaml"

    print_info "✓ Backup completed: $BACKUP_DIR"
}

# Delete all resources
cmd_delete() {
    connect
    print_warning "This will DELETE ALL resources in the signoz namespace!"
    read -p "Are you sure? Type 'DELETE' to confirm: " -r
    echo

    if [ "$REPLY" != "DELETE" ]; then
        print_info "Cancelled"
        exit 0
    fi

    print_info "Deleting all resources..."
    kubectl delete namespace signoz --wait=true
    print_info "✓ All resources deleted"
}

# Upgrade components
cmd_upgrade() {
    connect
    print_header "Upgrading components"

    print_info "Updating ClickHouse..."
    kubectl set image statefulset/clickhouse -n signoz clickhouse=clickhouse/clickhouse-server:23.11.1.2711-alpine
    kubectl rollout status statefulset/clickhouse -n signoz

    print_info "Updating OTEL Collector..."
    kubectl set image deployment/otel-collector -n signoz otel-collector=signoz/signoz-otel-collector:0.88.11
    kubectl rollout status deployment/otel-collector -n signoz

    print_info "Updating Query Service..."
    kubectl set image deployment/query-service -n signoz query-service=signoz/query-service:0.40.0
    kubectl rollout status deployment/query-service -n signoz

    print_info "Updating Frontend..."
    kubectl set image deployment/frontend -n signoz frontend=signoz/frontend:0.40.0
    kubectl rollout status deployment/frontend -n signoz

    print_info "✓ All components upgraded"
}

# Port forward
cmd_forward() {
    if [ -z "$1" ]; then
        print_error "Service name required"
        echo "Usage: $0 forward <service-name>"
        echo "Available services: frontend, query-service, clickhouse, alertmanager, otel-collector"
        exit 1
    fi

    connect

    case "$1" in
        frontend)
            print_info "Forwarding frontend (SigNoz UI) to localhost:3301..."
            kubectl port-forward -n signoz svc/frontend 3301:3301
            ;;
        query-service)
            print_info "Forwarding query-service to localhost:8080..."
            kubectl port-forward -n signoz svc/query-service 8080:8080
            ;;
        clickhouse)
            print_info "Forwarding ClickHouse to localhost:9000 (native) and localhost:8123 (HTTP)..."
            kubectl port-forward -n signoz svc/clickhouse 9000:9000 8123:8123
            ;;
        alertmanager)
            print_info "Forwarding AlertManager to localhost:9093..."
            kubectl port-forward -n signoz svc/alertmanager 9093:9093
            ;;
        otel-collector)
            print_info "Forwarding OTEL Collector to localhost:4318 (HTTP) and localhost:4317 (gRPC)..."
            kubectl port-forward -n signoz svc/otel-collector 4318:4318 4317:4317
            ;;
        *)
            print_error "Unknown service: $1"
            exit 1
            ;;
    esac
}

# Describe resource
cmd_describe() {
    if [ -z "$1" ]; then
        print_error "Resource name required"
        exit 1
    fi

    connect
    kubectl describe -n signoz "$1"
}

# Execute shell
cmd_exec() {
    if [ -z "$1" ]; then
        print_error "Pod name required"
        exit 1
    fi

    connect
    print_info "Opening shell in $1..."
    kubectl exec -it -n signoz "$1" -- /bin/sh
}

# Show resource usage
cmd_top() {
    connect
    print_header "Resource Usage"

    echo ""
    print_info "Nodes:"
    kubectl top nodes

    echo ""
    print_info "Pods:"
    kubectl top pods -n signoz --sort-by=memory
}

# Show events
cmd_events() {
    connect
    print_header "Recent Events"
    kubectl get events -n signoz --sort-by=.lastTimestamp | tail -50
}

# Cleanup failed pods
cmd_cleanup() {
    connect
    print_info "Cleaning up failed pods..."
    kubectl delete pods -n signoz --field-selector status.phase=Failed
    kubectl delete pods -n signoz --field-selector status.phase=Unknown
    print_info "✓ Cleanup completed"
}

# Open dashboard
cmd_dashboard() {
    connect
    print_info "Opening Kubernetes dashboard..."
    print_info "Creating service account..."

    kubectl create serviceaccount dashboard-admin -n kube-system --dry-run=client -o yaml | kubectl apply -f -
    kubectl create clusterrolebinding dashboard-admin --clusterrole=cluster-admin --serviceaccount=kube-system:dashboard-admin --dry-run=client -o yaml | kubectl apply -f -

    print_info "Getting access token..."
    TOKEN=$(kubectl -n kube-system create token dashboard-admin)

    echo ""
    print_info "Dashboard URL: https://console.cloud.google.com/kubernetes/workload?project=$PROJECT_ID"
    echo ""
    print_info "Token (copy this):"
    echo "$TOKEN"
}

# Main
case "${1:-}" in
    status)
        cmd_status
        ;;
    pods)
        cmd_pods
        ;;
    logs)
        cmd_logs "$2"
        ;;
    scale)
        cmd_scale "$2" "$3"
        ;;
    restart)
        cmd_restart "$2"
        ;;
    backup)
        cmd_backup
        ;;
    delete)
        cmd_delete
        ;;
    upgrade)
        cmd_upgrade
        ;;
    forward)
        cmd_forward "$2"
        ;;
    describe)
        cmd_describe "$2"
        ;;
    exec)
        cmd_exec "$2"
        ;;
    top)
        cmd_top
        ;;
    events)
        cmd_events
        ;;
    cleanup)
        cmd_cleanup
        ;;
    dashboard)
        cmd_dashboard
        ;;
    *)
        usage
        exit 1
        ;;
esac
