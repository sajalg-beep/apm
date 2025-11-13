# Enterprise Open-Source APM with SigNoz & OpenTelemetry

A complete, production-ready Application Performance Monitoring (APM) solution using open-source technologies.

## Features

- **Distributed Tracing**: Track requests across microservices
- **Metrics & Monitoring**: Infrastructure and application metrics
- **Log Management**: Centralized logging with correlation
- **Alerting**: Customizable alerts for critical events
- **Dashboards**: Pre-built and custom dashboards
- **100% Open Source**: No vendor lock-in

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Application Layer                       │
│  ┌──────────────┐              ┌──────────────┐            │
│  │  API Service │──────────────│Data Processor│            │
│  │   (Node.js)  │     HTTP     │   (Python)   │            │
│  └──────┬───────┘              └──────┬───────┘            │
│         │                              │                     │
│         │    OpenTelemetry (OTLP)     │                     │
│         └──────────────┬───────────────┘                     │
│                        ▼                                     │
├─────────────────────────────────────────────────────────────┤
│                  Observability Layer                         │
│         ┌──────────────────────────┐                        │
│         │ OpenTelemetry Collector  │                        │
│         │  - Traces   - Logs       │                        │
│         │  - Metrics  - Events     │                        │
│         └────────────┬─────────────┘                        │
│                      │                                       │
├─────────────────────────────────────────────────────────────┤
│                    Storage Layer                             │
│         ┌────────────▼─────────────┐                        │
│         │   ClickHouse Database    │                        │
│         │  - High Performance      │                        │
│         │  - Columnar Storage      │                        │
│         └────────────┬─────────────┘                        │
│                      │                                       │
├─────────────────────────────────────────────────────────────┤
│                 Visualization & Alerting                     │
│    ┌─────────────┐              ┌──────────────┐           │
│    │   SigNoz    │              │ AlertManager │           │
│    │  Frontend   │              │              │           │
│    │    UI       │              │   Alerts     │           │
│    └─────────────┘              └──────────────┘           │
└─────────────────────────────────────────────────────────────┘
```

## Tech Stack

### APM Platform
- **SigNoz**: Open-source APM and observability platform
- **ClickHouse**: High-performance columnar database
- **AlertManager**: Alert management and routing

### Instrumentation
- **OpenTelemetry**: Industry-standard observability framework
- **OTLP Protocol**: OpenTelemetry Protocol for data transmission

### Sample Applications
- **Node.js API Service**: Express.js with auto-instrumentation
- **Python Data Processor**: Flask with OpenTelemetry instrumentation

### Infrastructure Monitoring
- **Host Metrics**: CPU, Memory, Disk, Network
- **Docker Stats**: Container resource usage

## Deployment Options

### 🐳 Docker Compose (Local/Single Server)
Perfect for development, testing, and small-scale production deployments.

### ☸️ Google Kubernetes Engine (Production HA)
Enterprise-grade high-availability deployment on GKE with auto-scaling, load balancing, and managed infrastructure.

**Quick jump to:**
- [Docker Compose Setup](#docker-compose-setup) (below)
- [GKE Deployment Guide](GKE_DEPLOYMENT.md)
- [GKE Quick Start](k8s/GKE_QUICKSTART.md)

---

## Docker Compose Setup

### Prerequisites

- Docker Engine 20.10+
- Docker Compose 2.0+
- At least 4GB RAM available
- 10GB free disk space

### Quick Start

### 1. Clone and Setup

```bash
git clone <repository-url>
cd apm
```

### 2. Start the Stack

```bash
# Start all services
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f
```

### 3. Access the Dashboards

- **SigNoz UI**: http://localhost:3301
- **API Service**: http://localhost:3000
- **Data Processor**: http://localhost:5000
- **AlertManager**: http://localhost:9093

### 4. First Time Setup

1. Open SigNoz UI at http://localhost:3301
2. Complete the initial setup wizard
3. Navigate to "Services" to see your instrumented applications
4. Check "Traces" to view distributed traces
5. Visit "Dashboards" for metrics visualization

## Monitoring Your Applications

### View Traces

1. Go to **Services** in SigNoz
2. Click on `api-service` or `data-processor`
3. View traces, latency, error rates, and throughput
4. Click on individual traces to see the complete request flow

### Create Dashboards

1. Navigate to **Dashboards**
2. Click **New Dashboard**
3. Add panels for:
   - Request rate
   - Error rate
   - Latency percentiles (p50, p95, p99)
   - Infrastructure metrics

### Set Up Alerts

1. Go to **Alerts**
2. Click **New Alert**
3. Configure conditions:
   - High error rate (> 5%)
   - High latency (p99 > 1000ms)
   - Low throughput
   - High CPU/Memory usage

## Testing the System

The load generator automatically creates realistic traffic:

```bash
# View load generator logs
docker-compose logs -f load-generator

# Adjust load (edit docker-compose.yml)
environment:
  - CONCURRENT_USERS=5
  - REQUEST_INTERVAL=1

# Restart load generator
docker-compose restart load-generator
```

### Manual Testing

```bash
# Health check
curl http://localhost:3000/health

# Get users
curl http://localhost:3000/users

# Get specific user
curl http://localhost:3000/users/1

# Process data (cross-service call)
curl -X POST http://localhost:3000/process \
  -H "Content-Type: application/json" \
  -d '{"data": ["item1", "item2", "item3"]}'

# Slow endpoint (test latency)
curl http://localhost:3000/slow

# Error endpoint (test error tracking)
curl http://localhost:3000/error
```

## Key Metrics & Traces

### What You'll See

1. **Distributed Traces**
   - API Service → Data Processor calls
   - Complete request journey
   - Service dependencies
   - Bottleneck identification

2. **Application Metrics**
   - Request rate (requests/second)
   - Error rate (%)
   - Latency (p50, p95, p99)
   - Throughput

3. **Infrastructure Metrics**
   - CPU usage per container
   - Memory consumption
   - Network I/O
   - Disk usage

4. **Custom Attributes**
   - User IDs
   - Operation types
   - Business metrics
   - Custom tags

## Configuration

### Environment Variables

See `.env.example` for all configurable options:

```bash
# Copy example file
cp .env.example .env

# Edit configuration
nano .env

# Restart services
docker-compose up -d
```

### OpenTelemetry Collector

Edit `config/otel-collector-config.yaml` to:
- Add new receivers
- Configure processors
- Add exporters
- Modify pipelines

### AlertManager

Edit `config/alertmanager/alertmanager.yml` to:
- Configure email notifications
- Add Slack webhooks
- Set up PagerDuty
- Customize alert routing

## Alerting Setup

### Email Alerts

1. Edit `config/alertmanager/alertmanager.yml`
2. Uncomment email configuration
3. Add SMTP credentials
4. Restart AlertManager

```yaml
email_configs:
  - to: 'your-email@example.com'
    from: 'alertmanager@example.com'
    smarthost: 'smtp.gmail.com:587'
    auth_username: 'your-email@gmail.com'
    auth_password: 'your-app-password'
```

### Slack Alerts

1. Create Slack webhook URL
2. Update `config/alertmanager/alertmanager.yml`
3. Add webhook configuration

```yaml
slack_configs:
  - api_url: 'https://hooks.slack.com/services/YOUR/WEBHOOK/URL'
    channel: '#alerts'
    title: 'Alert: {{ .GroupLabels.alertname }}'
```

## Instrumenting Your Own Applications

### Node.js Application

```javascript
// Install dependencies
npm install @opentelemetry/sdk-node \
            @opentelemetry/auto-instrumentations-node \
            @opentelemetry/exporter-trace-otlp-http

// Create tracing.js
const { NodeSDK } = require('@opentelemetry/sdk-node');
const { getNodeAutoInstrumentations } = require('@opentelemetry/auto-instrumentations-node');
const { OTLPTraceExporter } = require('@opentelemetry/exporter-trace-otlp-http');

const sdk = new NodeSDK({
  traceExporter: new OTLPTraceExporter({
    url: 'http://localhost:4318/v1/traces',
  }),
  instrumentations: [getNodeAutoInstrumentations()],
});

sdk.start();

// Import BEFORE your application code
require('./tracing');
require('./app');
```

### Python Application

```python
# Install dependencies
pip install opentelemetry-api \
            opentelemetry-sdk \
            opentelemetry-instrumentation-flask \
            opentelemetry-exporter-otlp-proto-http

# Add to your application
from opentelemetry import trace
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.flask import FlaskInstrumentor

provider = TracerProvider()
processor = BatchSpanProcessor(
    OTLPSpanExporter(endpoint="http://localhost:4318/v1/traces")
)
provider.add_span_processor(processor)
trace.set_tracer_provider(provider)

# Instrument Flask
FlaskInstrumentor().instrument_app(app)
```

### Other Languages

SigNoz and OpenTelemetry support:
- Java
- Go
- .NET
- Ruby
- PHP
- Rust

See [OpenTelemetry documentation](https://opentelemetry.io/docs/) for language-specific guides.

## Troubleshooting

### Services Not Starting

```bash
# Check logs
docker-compose logs

# Check specific service
docker-compose logs clickhouse
docker-compose logs otel-collector

# Restart services
docker-compose restart
```

### No Data in SigNoz

1. Check if applications are sending data:
   ```bash
   docker-compose logs api-service | grep -i otel
   ```

2. Verify OpenTelemetry Collector:
   ```bash
   curl http://localhost:13133
   ```

3. Check ClickHouse connection:
   ```bash
   docker-compose exec clickhouse clickhouse-client --query "SELECT count() FROM signoz_traces.signoz_index_v2"
   ```

### High Resource Usage

```bash
# View resource usage
docker stats

# Reduce load
docker-compose stop load-generator

# Adjust ClickHouse memory
# Edit config/clickhouse/clickhouse-config.xml
<max_memory_usage>4000000000</max_memory_usage>
```

### Port Conflicts

If ports are already in use, edit `docker-compose.yml`:

```yaml
ports:
  - "3302:3301"  # Change SigNoz port
  - "3001:3000"  # Change API port
```

## Production Considerations

### Security

- [ ] Enable authentication for SigNoz
- [ ] Configure TLS/SSL certificates
- [ ] Set up firewall rules
- [ ] Use secrets management
- [ ] Enable ClickHouse authentication
- [ ] Restrict network access

### Scalability

- [ ] Use ClickHouse cluster for high load
- [ ] Deploy multiple OTEL collectors
- [ ] Add load balancer
- [ ] Configure data retention policies
- [ ] Set up backup strategy

### Data Retention

Edit ClickHouse TTL settings:

```sql
ALTER TABLE signoz_traces.signoz_index_v2
MODIFY TTL toDateTime(timestamp) + INTERVAL 30 DAY;
```

### Backup

```bash
# Backup ClickHouse data
docker-compose exec clickhouse clickhouse-client \
  --query "BACKUP DATABASE signoz_traces TO Disk('backups', 'backup.zip')"

# Backup configuration
tar -czf config-backup.tar.gz config/
```

## Architecture Details

### Data Flow

1. **Application** generates telemetry (traces, metrics, logs)
2. **OpenTelemetry SDK** batches and exports data via OTLP
3. **OTEL Collector** receives, processes, and routes data
4. **ClickHouse** stores data in optimized columnar format
5. **Query Service** provides API for data retrieval
6. **Frontend UI** visualizes data and manages configuration
7. **AlertManager** evaluates rules and sends notifications

### Components

#### SigNoz Frontend (Port 3301)
- Web UI for visualization
- Dashboard management
- Alert configuration
- Service topology

#### Query Service (Port 8080)
- Backend API
- Query processing
- Alert evaluation
- Data aggregation

#### OpenTelemetry Collector (Ports 4317, 4318)
- Receive telemetry data
- Process and enrich data
- Export to ClickHouse
- Infrastructure monitoring

#### ClickHouse (Ports 9000, 8123)
- Trace storage
- Metric storage
- Log storage
- Fast aggregations

#### AlertManager (Port 9093)
- Alert routing
- Notification delivery
- Alert grouping
- Silence management

## Production Deployment (GKE)

For production deployments with high availability, auto-scaling, and managed infrastructure, deploy to Google Kubernetes Engine:

### Quick GKE Deployment

```bash
# Set environment variables
export GCP_PROJECT_ID="your-project-id"
export GKE_REGION="us-central1"
export SIGNOZ_DOMAIN="signoz.yourdomain.com"

# Deploy (takes ~25-30 minutes)
cd k8s
./deploy-gke.sh
```

### GKE Features

✅ **High Availability**
- 3 ClickHouse replicas with automatic failover
- 3 Zookeeper nodes for coordination
- 3-10 OTEL Collector pods with auto-scaling
- Pod anti-affinity across nodes

✅ **Auto-Scaling**
- Horizontal Pod Autoscaler (HPA) for all services
- Cluster autoscaling (3-10 nodes)
- Scales based on CPU and memory usage

✅ **Production Ready**
- SSL/TLS certificates (Google-managed)
- Load balancing across replicas
- Persistent SSD storage
- Pod disruption budgets
- Network policies
- Resource limits and quotas

✅ **Monitoring & Operations**
- GKE monitoring integration
- Automated health checks
- Rolling updates with zero downtime
- Backup and restore scripts

### GKE Documentation

- **[GKE Deployment Guide](GKE_DEPLOYMENT.md)** - Complete guide with architecture, scaling, monitoring
- **[GKE Quick Start](k8s/GKE_QUICKSTART.md)** - Deploy in 15 minutes
- **[Management Scripts](k8s/manage-gke.sh)** - Common operations (scale, backup, logs, etc.)

### GKE Cost Estimate

**Monthly costs (us-central1):**
- Compute (3 nodes): ~$350/month
- Storage (330GB SSD): ~$60/month
- Load Balancer: ~$18/month
- Network: ~$50-100/month

**Total: ~$480-530/month**

*Can be reduced to ~$200/month using preemptible/spot instances*

---

## Monitoring Checklist

- [ ] Service health checks configured
- [ ] Error rate alerts set up
- [ ] Latency alerts configured
- [ ] Infrastructure monitoring active
- [ ] Custom dashboards created
- [ ] Notification channels tested
- [ ] Data retention configured
- [ ] Backup strategy implemented

## Additional Resources

### Documentation
- [SigNoz Documentation](https://signoz.io/docs/)
- [OpenTelemetry Documentation](https://opentelemetry.io/docs/)
- [ClickHouse Documentation](https://clickhouse.com/docs/)
- [AlertManager Documentation](https://prometheus.io/docs/alerting/latest/alertmanager/)
- [GKE Documentation](https://cloud.google.com/kubernetes-engine/docs)

### This Repository
- [Architecture Documentation](ARCHITECTURE.md)
- [Quick Start Guide](QUICKSTART.md)
- [Contributing Guide](CONTRIBUTING.md)
- [GKE Deployment Guide](GKE_DEPLOYMENT.md)
- [GKE Quick Start](k8s/GKE_QUICKSTART.md)

## Support

For issues and questions:
- SigNoz Community Slack
- OpenTelemetry Community
- GitHub Issues

## License

This project is provided as-is for educational and production use.

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

---

**Built with ❤️ using 100% Open Source Technologies**
