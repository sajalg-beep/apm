# Contributing Guide

Thank you for your interest in contributing to this Enterprise APM project!

## Getting Started

1. Fork the repository
2. Clone your fork
3. Create a feature branch
4. Make your changes
5. Test thoroughly
6. Submit a pull request

## Development Setup

```bash
# Clone the repository
git clone <your-fork-url>
cd apm

# Start development environment
make up

# View logs
make logs

# Run tests
make test
```

## Code Standards

### OpenTelemetry Instrumentation

When adding new services:

1. Always initialize OpenTelemetry before application code
2. Use semantic conventions for attribute names
3. Add meaningful span events
4. Record exceptions properly
5. Set span status appropriately

### Configuration

- Keep sensitive data in environment variables
- Document all configuration options
- Provide sensible defaults
- Use `.env.example` for templates

### Documentation

- Update README.md for user-facing changes
- Update ARCHITECTURE.md for architectural changes
- Add inline comments for complex logic
- Include examples where helpful

## Testing

### Manual Testing

```bash
# Test all endpoints
make test

# Check service health
make health

# Monitor logs
make logs
```

### Load Testing

```bash
# Adjust load generator settings
# Edit docker-compose.yml
environment:
  - CONCURRENT_USERS=10
  - REQUEST_INTERVAL=0.5

# Restart load generator
docker-compose restart load-generator
```

## Submitting Changes

### Pull Request Process

1. Update documentation
2. Add tests if applicable
3. Ensure all services start successfully
4. Verify traces appear in SigNoz
5. Write clear commit messages
6. Reference any related issues

### Commit Message Format

```
<type>: <subject>

<body>

<footer>
```

Types:
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation
- `refactor`: Code refactoring
- `test`: Tests
- `chore`: Maintenance

Example:
```
feat: add Redis cache instrumentation

- Add OpenTelemetry instrumentation for Redis
- Configure cache spans with proper attributes
- Add cache hit/miss metrics

Closes #123
```

## Adding New Services

### 1. Create Service Directory

```bash
mkdir -p services/my-service
```

### 2. Add OpenTelemetry Instrumentation

Follow the patterns in `api-service` or `data-processor`.

### 3. Update Docker Compose

```yaml
my-service:
  build:
    context: ./services/my-service
  environment:
    - OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4318
    - OTEL_SERVICE_NAME=my-service
  depends_on:
    - otel-collector
  networks:
    - signoz-network
```

### 4. Document the Service

Update README.md with:
- Service purpose
- API endpoints
- Configuration options
- Example usage

## Adding Custom Dashboards

1. Create dashboard in SigNoz UI
2. Export dashboard JSON
3. Add to `config/dashboards/`
4. Document usage in README

## Adding Alert Rules

1. Define alert conditions
2. Add to `config/alertmanager/`
3. Test alert triggering
4. Document in README

## Questions?

Open an issue or start a discussion!

## License

By contributing, you agree that your contributions will be licensed under the same license as the project.
