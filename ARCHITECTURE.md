# Architecture Documentation

## Overview

This APM solution uses a modern, cloud-native architecture designed for scalability, reliability, and observability.

## System Architecture

### Layers

#### 1. Application Layer
- **API Service** (Node.js + Express)
  - REST API endpoints
  - Business logic
  - Auto-instrumented with OpenTelemetry
  - Calls downstream services

- **Data Processor** (Python + Flask)
  - Data processing operations
  - Computational tasks
  - Auto-instrumented with OpenTelemetry
  - Independent microservice

#### 2. Instrumentation Layer
- **OpenTelemetry SDK**
  - Language-specific SDKs
  - Auto-instrumentation for frameworks
  - Custom instrumentation support
  - Batch processing and optimization

#### 3. Collection Layer
- **OpenTelemetry Collector**
  - Vendor-agnostic telemetry receiver
  - Data processing and enrichment
  - Multiple protocol support (OTLP, Jaeger, Zipkin)
  - Infrastructure monitoring

#### 4. Storage Layer
- **ClickHouse**
  - Columnar database for fast analytics
  - Optimized for time-series data
  - Efficient compression
  - High ingestion rate

#### 5. Query & API Layer
- **SigNoz Query Service**
  - REST API for data access
  - Query optimization
  - Alert evaluation
  - Metrics aggregation

#### 6. Visualization Layer
- **SigNoz Frontend**
  - Web-based UI
  - Real-time dashboards
  - Trace visualization
  - Alert management

- **AlertManager**
  - Alert routing
  - Notification delivery
  - Alert grouping and deduplication

## Data Flow

### Trace Data Flow

```
Application
    │
    ├─→ Generate Span
    │
    ├─→ Add Attributes & Events
    │
    ├─→ OpenTelemetry SDK
    │       │
    │       ├─→ Batch Spans
    │       │
    │       └─→ Export via OTLP
    │
    ▼
OTEL Collector
    │
    ├─→ Receive (OTLP/Jaeger/Zipkin)
    │
    ├─→ Process (enrich, filter, sample)
    │
    └─→ Export to ClickHouse
    │
    ▼
ClickHouse
    │
    ├─→ Store in signoz_traces DB
    │
    └─→ Index for fast queries
    │
    ▼
Query Service
    │
    ├─→ Execute queries
    │
    ├─→ Aggregate data
    │
    └─→ Return results
    │
    ▼
Frontend UI
    │
    └─→ Visualize traces
```

### Metrics Data Flow

```
Application/Infrastructure
    │
    ├─→ Collect Metrics
    │
    ├─→ OpenTelemetry SDK
    │
    ▼
OTEL Collector
    │
    ├─→ hostmetrics receiver
    ├─→ docker_stats receiver
    ├─→ prometheus receiver
    │
    ├─→ Process & Enrich
    │
    └─→ Export to ClickHouse
    │
    ▼
ClickHouse
    │
    └─→ Store in signoz_metrics DB
    │
    ▼
Query Service
    │
    ├─→ Aggregate metrics
    ├─→ Evaluate alerts
    │
    ▼
Frontend UI / AlertManager
```

## Component Details

### OpenTelemetry Collector

**Receivers:**
- `otlp`: OTLP protocol (gRPC & HTTP)
- `jaeger`: Jaeger protocol
- `zipkin`: Zipkin protocol
- `hostmetrics`: Host system metrics
- `docker_stats`: Container metrics
- `prometheus`: Prometheus metrics

**Processors:**
- `batch`: Batching for efficiency
- `memory_limiter`: Prevent OOM
- `resourcedetection`: Add cloud/host metadata
- `attributes`: Custom attribute manipulation
- `resource`: Resource attribute modification

**Exporters:**
- `clickhousetraces`: Trace data to ClickHouse
- `clickhousemetricswrite`: Metrics to ClickHouse
- `clickhouselogsexporter`: Logs to ClickHouse
- `prometheus`: Internal metrics
- `logging`: Debug output

### ClickHouse Schema

**Traces Database:**
```
signoz_traces/
  ├── signoz_index_v2      (main trace index)
  ├── signoz_spans         (span details)
  └── signoz_error_index   (error traces)
```

**Metrics Database:**
```
signoz_metrics/
  ├── time_series_v2       (time series data)
  ├── samples_v2           (metric samples)
  └── distributed_*        (distributed tables)
```

**Logs Database:**
```
signoz_logs/
  ├── logs                 (log entries)
  └── distributed_logs     (distributed table)
```

### Network Ports

| Service | Port | Protocol | Purpose |
|---------|------|----------|---------|
| SigNoz Frontend | 3301 | HTTP | Web UI |
| Query Service | 8080 | HTTP | API |
| Query Service | 8085 | HTTP | Metrics |
| OTEL Collector | 4317 | gRPC | OTLP gRPC |
| OTEL Collector | 4318 | HTTP | OTLP HTTP |
| OTEL Collector | 14250 | gRPC | Jaeger gRPC |
| OTEL Collector | 14268 | HTTP | Jaeger Thrift |
| OTEL Collector | 9411 | HTTP | Zipkin |
| OTEL Collector | 8888 | HTTP | Metrics |
| OTEL Collector | 8889 | HTTP | Prometheus exporter |
| OTEL Collector | 13133 | HTTP | Health check |
| ClickHouse | 9000 | TCP | Native protocol |
| ClickHouse | 8123 | HTTP | HTTP interface |
| AlertManager | 9093 | HTTP | Web UI & API |
| API Service | 3000 | HTTP | Application API |
| Data Processor | 5000 | HTTP | Application API |

## Scalability Considerations

### Horizontal Scaling

**OTEL Collector:**
```yaml
# Deploy multiple collectors behind load balancer
otel-collector-1:
  image: signoz/signoz-otel-collector
  # ... config

otel-collector-2:
  image: signoz/signoz-otel-collector
  # ... config

nginx:
  # Load balance across collectors
  upstream otel-collectors {
    server otel-collector-1:4318;
    server otel-collector-2:4318;
  }
```

**ClickHouse Cluster:**
```yaml
# Use ClickHouse cluster mode
clickhouse-01:
  image: clickhouse/clickhouse-server
  # ... config with cluster setup

clickhouse-02:
  image: clickhouse/clickhouse-server
  # ... config with cluster setup

clickhouse-03:
  image: clickhouse/clickhouse-server
  # ... config with cluster setup
```

### Vertical Scaling

**Resource Limits:**
```yaml
services:
  clickhouse:
    deploy:
      resources:
        limits:
          cpus: '4'
          memory: 8G
        reservations:
          cpus: '2'
          memory: 4G
```

## High Availability

### Data Redundancy
- ClickHouse replication
- Distributed tables
- Backup strategies

### Service Redundancy
- Multiple OTEL collectors
- Load balancing
- Health checks
- Auto-restart policies

## Security

### Network Security
- Internal Docker network
- Port exposure control
- Firewall rules

### Data Security
- ClickHouse authentication
- TLS/SSL encryption
- Secrets management
- Access control

### Application Security
- API authentication
- Rate limiting
- Input validation
- Audit logging

## Monitoring the Monitor

### Internal Metrics

**OTEL Collector Metrics:**
- Receiver metrics (received spans/metrics/logs)
- Processor metrics (processed, dropped)
- Exporter metrics (sent, failed)
- Queue metrics (size, utilization)

**ClickHouse Metrics:**
- Query performance
- Insert rate
- Storage usage
- Replication lag

**Query Service Metrics:**
- API latency
- Query execution time
- Cache hit rate
- Error rate

### Health Checks

All services expose health endpoints:
- `/health` - Application health
- `/metrics` - Prometheus metrics
- `/ready` - Readiness probe

## Performance Optimization

### Data Retention
```sql
-- Set TTL on traces (30 days)
ALTER TABLE signoz_traces.signoz_index_v2
MODIFY TTL toDateTime(timestamp) + INTERVAL 30 DAY;

-- Set TTL on metrics (90 days)
ALTER TABLE signoz_metrics.time_series_v2
MODIFY TTL toDateTime(timestamp) + INTERVAL 90 DAY;
```

### Sampling
```yaml
# In OTEL Collector config
processors:
  probabilistic_sampler:
    sampling_percentage: 10  # Sample 10% of traces
```

### Query Optimization
- Use materialized views
- Partition tables by time
- Optimize indexes
- Cache frequent queries

## Disaster Recovery

### Backup Strategy
1. **Configuration Backup**: Daily
2. **ClickHouse Data**: Incremental hourly, full daily
3. **Alert Rules**: Version controlled

### Recovery Procedures
1. Restore configuration
2. Restore ClickHouse data
3. Verify data integrity
4. Resume monitoring

## Future Enhancements

- [ ] Add Kubernetes support
- [ ] Implement distributed tracing across regions
- [ ] Add custom metrics and dashboards
- [ ] Integrate with CI/CD pipelines
- [ ] Add anomaly detection
- [ ] Implement service mesh integration
- [ ] Add cost analysis dashboards
