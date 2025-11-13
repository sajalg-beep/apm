.PHONY: help up down restart logs status clean build test health dashboard

help:
	@echo "Enterprise APM Stack - Available Commands:"
	@echo ""
	@echo "  make up          - Start all services"
	@echo "  make down        - Stop all services"
	@echo "  make restart     - Restart all services"
	@echo "  make logs        - View all logs"
	@echo "  make status      - Check service status"
	@echo "  make health      - Check health of all services"
	@echo "  make clean       - Remove all data (destructive!)"
	@echo "  make build       - Rebuild all containers"
	@echo "  make test        - Run test requests"
	@echo "  make dashboard   - Open SigNoz dashboard"
	@echo ""

up:
	@echo "🚀 Starting APM stack..."
	docker-compose up -d
	@echo ""
	@echo "✅ Services started!"
	@echo ""
	@echo "📊 SigNoz UI:       http://localhost:3301"
	@echo "🔧 API Service:     http://localhost:3000"
	@echo "🐍 Data Processor:  http://localhost:5000"
	@echo "🔔 AlertManager:    http://localhost:9093"
	@echo ""

down:
	@echo "⏹️  Stopping APM stack..."
	docker-compose down
	@echo "✅ Services stopped!"

restart:
	@echo "♻️  Restarting APM stack..."
	docker-compose restart
	@echo "✅ Services restarted!"

logs:
	docker-compose logs -f

logs-api:
	docker-compose logs -f api-service

logs-python:
	docker-compose logs -f data-processor

logs-otel:
	docker-compose logs -f otel-collector

logs-signoz:
	docker-compose logs -f query-service frontend

status:
	@echo "📊 Service Status:"
	@echo ""
	docker-compose ps

health:
	@echo "🏥 Checking service health..."
	@echo ""
	@echo -n "API Service:       "
	@curl -sf http://localhost:3000/health > /dev/null && echo "✅ Healthy" || echo "❌ Unhealthy"
	@echo -n "Data Processor:    "
	@curl -sf http://localhost:5000/health > /dev/null && echo "✅ Healthy" || echo "❌ Unhealthy"
	@echo -n "SigNoz Frontend:   "
	@curl -sf http://localhost:3301 > /dev/null && echo "✅ Healthy" || echo "❌ Unhealthy"
	@echo -n "OTEL Collector:    "
	@curl -sf http://localhost:13133 > /dev/null && echo "✅ Healthy" || echo "❌ Unhealthy"
	@echo ""

clean:
	@echo "⚠️  WARNING: This will remove all data!"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		echo "🗑️  Cleaning up..."; \
		docker-compose down -v; \
		rm -rf data/; \
		echo "✅ Cleanup complete!"; \
	else \
		echo "❌ Cancelled"; \
	fi

build:
	@echo "🔨 Building containers..."
	docker-compose build --no-cache
	@echo "✅ Build complete!"

test:
	@echo "🧪 Running test requests..."
	@echo ""
	@echo "Testing API Service:"
	curl -s http://localhost:3000/health | jq .
	@echo ""
	@echo "Testing Users endpoint:"
	curl -s http://localhost:3000/users | jq '.users | length'
	@echo ""
	@echo "Testing cross-service call:"
	curl -s -X POST http://localhost:3000/process \
		-H "Content-Type: application/json" \
		-d '{"data": ["test1", "test2"]}' | jq .
	@echo ""
	@echo "✅ Tests complete! Check SigNoz UI for traces."

dashboard:
	@echo "🌐 Opening SigNoz dashboard..."
	@command -v open >/dev/null 2>&1 && open http://localhost:3301 || \
	 command -v xdg-open >/dev/null 2>&1 && xdg-open http://localhost:3301 || \
	 echo "Please open http://localhost:3301 in your browser"

backup:
	@echo "💾 Creating backup..."
	@mkdir -p backups
	@tar -czf backups/config-backup-$$(date +%Y%m%d-%H%M%S).tar.gz config/
	@echo "✅ Backup created in backups/"

install:
	@echo "📦 Checking prerequisites..."
	@command -v docker >/dev/null 2>&1 || { echo "❌ Docker is not installed!"; exit 1; }
	@command -v docker-compose >/dev/null 2>&1 || { echo "❌ Docker Compose is not installed!"; exit 1; }
	@echo "✅ Prerequisites satisfied!"
	@echo ""
	@echo "Run 'make up' to start the stack"
