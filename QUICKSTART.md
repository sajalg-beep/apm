# Quick Start Guide

Get your enterprise APM running in 5 minutes!

## Prerequisites Check

```bash
# Check Docker
docker --version
# Should show: Docker version 20.10+

# Check Docker Compose
docker-compose --version
# Should show: Docker Compose version 2.0+
```

## Installation

### Step 1: Clone Repository

```bash
git clone <repository-url>
cd apm
```

### Step 2: Start Services

```bash
# Using Make (recommended)
make up

# Or using Docker Compose directly
docker-compose up -d
```

### Step 3: Wait for Services

```bash
# Check status (wait until all services are healthy)
make status

# Or
docker-compose ps
```

Wait about 2-3 minutes for all services to initialize.

### Step 4: Access SigNoz

Open your browser to: **http://localhost:3301**

Complete the initial setup wizard.

## Verify Everything Works

### Check Service Health

```bash
make health
```

Expected output:
```
🏥 Checking service health...

API Service:       ✅ Healthy
Data Processor:    ✅ Healthy
SigNoz Frontend:   ✅ Healthy
OTEL Collector:    ✅ Healthy
```

### View Live Traces

1. Open SigNoz: http://localhost:3301
2. Click on **"Services"** in left menu
3. You should see:
   - `api-service`
   - `data-processor`
4. Click on a service to see traces

### Generate Test Traffic

```bash
# Run test requests
make test

# Or manual test
curl http://localhost:3000/users
```

### Check Traces in SigNoz

1. Go to **"Traces"** tab
2. You should see recent traces
3. Click on a trace to see details
4. Notice the distributed tracing between services

## Key URLs

| Service | URL | Description |
|---------|-----|-------------|
| SigNoz UI | http://localhost:3301 | Main dashboard |
| API Service | http://localhost:3000 | Node.js API |
| Data Processor | http://localhost:5000 | Python service |
| AlertManager | http://localhost:9093 | Alerts |

## Next Steps

### 1. Explore Traces

- **Services**: View service metrics and traces
- **Traces**: Search and filter traces
- **Service Map**: See service dependencies

### 2. Create Dashboard

1. Click **"Dashboards"**
2. Click **"New Dashboard"**
3. Add panels for:
   - Request rate
   - Error rate
   - P99 latency

### 3. Set Up Alerts

1. Go to **"Alerts"**
2. Click **"New Alert"**
3. Create alert for:
   - Error rate > 5%
   - P99 latency > 1000ms

### 4. View Infrastructure Metrics

1. Go to **"Dashboards"**
2. Look for host metrics:
   - CPU usage
   - Memory usage
   - Disk I/O
   - Network traffic

## Common Commands

```bash
# View all logs
make logs

# View specific service logs
docker-compose logs -f api-service

# Restart services
make restart

# Stop everything
make down

# Clean all data (careful!)
make clean
```

## Troubleshooting

### Services won't start

```bash
# Check Docker is running
docker info

# Check for port conflicts
lsof -i :3301
lsof -i :4317

# View error logs
make logs
```

### No data in SigNoz

```bash
# Check if collector is receiving data
curl http://localhost:13133

# Check application logs
docker-compose logs api-service | grep -i otel

# Restart services
make restart
```

### Out of memory

```bash
# Stop load generator
docker-compose stop load-generator

# Reduce ClickHouse memory
# Edit config/clickhouse/clickhouse-config.xml
```

## Testing Cross-Service Tracing

```bash
# This call traces through both services
curl -X POST http://localhost:3000/process \
  -H "Content-Type: application/json" \
  -d '{"data": ["item1", "item2", "item3"]}'

# Then check SigNoz to see the trace
# api-service -> data-processor
```

## What's Being Monitored?

### Traces
- All HTTP requests
- Cross-service calls
- Database queries (simulated)
- Errors and exceptions

### Metrics
- Request rate (requests/second)
- Error rate (%)
- Latency (p50, p95, p99)
- CPU usage per container
- Memory usage
- Network I/O
- Disk usage

### Logs
- Application logs
- Error logs
- Request logs

## Production Checklist

Before deploying to production:

- [ ] Set up authentication for SigNoz
- [ ] Configure TLS/SSL
- [ ] Set up email/Slack alerts
- [ ] Configure data retention
- [ ] Set up backups
- [ ] Review security settings
- [ ] Configure firewall rules
- [ ] Test disaster recovery

## Getting Help

- Check the full [README.md](README.md)
- Review [ARCHITECTURE.md](ARCHITECTURE.md)
- Check [SigNoz docs](https://signoz.io/docs/)
- Check [OpenTelemetry docs](https://opentelemetry.io/docs/)

## What's Next?

1. **Instrument your own application**
   - See examples in `services/api-service` and `services/data-processor`
   - Follow the OpenTelemetry setup patterns

2. **Create custom dashboards**
   - Use SigNoz query builder
   - Create panels for your KPIs

3. **Set up alerting**
   - Configure email/Slack notifications
   - Create meaningful alert conditions

4. **Scale the system**
   - Add more OTEL collectors
   - Set up ClickHouse cluster
   - Configure load balancing

---

**You now have a production-grade APM system running! 🎉**
