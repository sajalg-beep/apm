import os
import time
import random
import logging
from datetime import datetime
from flask import Flask, request, jsonify
from opentelemetry import trace
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.resources import Resource
from opentelemetry.semconv.resource import ResourceAttributes
from opentelemetry.instrumentation.flask import FlaskInstrumentor
from opentelemetry.instrumentation.requests import RequestsInstrumentor
from opentelemetry.trace import Status, StatusCode

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# OpenTelemetry configuration
SERVICE_NAME = os.getenv('OTEL_SERVICE_NAME', 'data-processor')
SERVICE_VERSION = os.getenv('SERVICE_VERSION', '1.0.0')
DEPLOYMENT_ENV = os.getenv('DEPLOYMENT_ENVIRONMENT', 'production')
OTLP_ENDPOINT = os.getenv('OTEL_EXPORTER_OTLP_ENDPOINT', 'http://localhost:4318')

# Create resource with service information
resource = Resource(attributes={
    ResourceAttributes.SERVICE_NAME: SERVICE_NAME,
    ResourceAttributes.SERVICE_VERSION: SERVICE_VERSION,
    ResourceAttributes.DEPLOYMENT_ENVIRONMENT: DEPLOYMENT_ENV,
})

# Configure tracer provider
provider = TracerProvider(resource=resource)
processor = BatchSpanProcessor(
    OTLPSpanExporter(
        endpoint=f"{OTLP_ENDPOINT}/v1/traces",
        headers={}
    )
)
provider.add_span_processor(processor)
trace.set_tracer_provider(provider)

# Get tracer
tracer = trace.get_tracer(__name__)

# Initialize Flask app
app = Flask(__name__)

# Instrument Flask and requests
FlaskInstrumentor().instrument_app(app)
RequestsInstrumentor().instrument()

logger.info(f"✅ OpenTelemetry initialized for {SERVICE_NAME}")
logger.info(f"🔗 OTLP Endpoint: {OTLP_ENDPOINT}")


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'service': SERVICE_NAME,
        'timestamp': datetime.utcnow().isoformat()
    }), 200


@app.route('/', methods=['GET'])
def root():
    """Root endpoint with service information"""
    with tracer.start_as_current_span('handle-root-request') as span:
        span.add_event('Processing root request')
        span.set_attribute('http.route', '/')

        return jsonify({
            'message': 'Data Processor Service',
            'service': SERVICE_NAME,
            'version': SERVICE_VERSION,
            'endpoints': {
                '/': 'This endpoint',
                '/health': 'Health check',
                '/analyze': 'Analyze data (POST)',
                '/compute': 'Perform computation (POST)',
                '/transform': 'Transform data (POST)'
            }
        }), 200


@app.route('/analyze', methods=['POST'])
def analyze():
    """Analyze incoming data"""
    with tracer.start_as_current_span('analyze-data') as span:
        try:
            data = request.get_json()

            if not data or 'data' not in data:
                span.set_status(Status(StatusCode.ERROR, 'Missing data field'))
                return jsonify({'error': 'Missing data field'}), 400

            input_data = data['data']
            span.set_attribute('data.length', len(input_data) if isinstance(input_data, (list, str)) else 0)
            span.add_event('Starting data analysis')

            logger.info(f'Analyzing data of length: {len(input_data) if isinstance(input_data, (list, str)) else 0}')

            # Simulate data analysis with some processing time
            processing_time = random.uniform(0.05, 0.3)
            time.sleep(processing_time)

            # Perform some "analysis"
            result = {
                'original': input_data,
                'length': len(input_data) if isinstance(input_data, (list, str)) else 0,
                'processed_at': datetime.utcnow().isoformat(),
                'processing_time_ms': round(processing_time * 1000, 2),
                'analysis': {
                    'complexity': 'medium',
                    'score': random.uniform(0.5, 1.0),
                    'recommendations': ['Optimize data structure', 'Consider caching']
                }
            }

            span.set_attribute('analysis.score', result['analysis']['score'])
            span.set_attribute('processing.time_ms', result['processing_time_ms'])
            span.add_event('Analysis completed successfully')

            logger.info(f'Analysis completed in {result["processing_time_ms"]}ms')

            return jsonify({
                'success': True,
                'result': result
            }), 200

        except Exception as e:
            span.record_exception(e)
            span.set_status(Status(StatusCode.ERROR, str(e)))
            logger.error(f'Error analyzing data: {str(e)}', exc_info=True)

            return jsonify({
                'error': 'Failed to analyze data',
                'message': str(e)
            }), 500


@app.route('/compute', methods=['POST'])
def compute():
    """Perform heavy computation"""
    with tracer.start_as_current_span('compute-operation') as span:
        try:
            data = request.get_json()
            operation = data.get('operation', 'sum')
            numbers = data.get('numbers', [])

            span.set_attribute('compute.operation', operation)
            span.set_attribute('compute.input_size', len(numbers))

            logger.info(f'Computing {operation} on {len(numbers)} numbers')

            # Simulate computation
            with tracer.start_as_current_span('perform-calculation') as compute_span:
                start_time = time.time()

                if operation == 'sum':
                    result = sum(numbers)
                elif operation == 'avg':
                    result = sum(numbers) / len(numbers) if numbers else 0
                elif operation == 'max':
                    result = max(numbers) if numbers else 0
                elif operation == 'min':
                    result = min(numbers) if numbers else 0
                else:
                    result = 0

                # Add some processing delay
                time.sleep(random.uniform(0.1, 0.5))

                compute_time = (time.time() - start_time) * 1000
                compute_span.set_attribute('compute.result', result)
                compute_span.set_attribute('compute.time_ms', compute_time)

            logger.info(f'Computation completed: {operation} = {result}')

            return jsonify({
                'success': True,
                'operation': operation,
                'result': result,
                'input_size': len(numbers),
                'compute_time_ms': round(compute_time, 2)
            }), 200

        except Exception as e:
            span.record_exception(e)
            span.set_status(Status(StatusCode.ERROR, str(e)))
            logger.error(f'Error in computation: {str(e)}', exc_info=True)

            return jsonify({
                'error': 'Computation failed',
                'message': str(e)
            }), 500


@app.route('/transform', methods=['POST'])
def transform():
    """Transform data structure"""
    with tracer.start_as_current_span('transform-data') as span:
        try:
            data = request.get_json()
            input_data = data.get('data', {})
            transform_type = data.get('type', 'uppercase')

            span.set_attribute('transform.type', transform_type)
            span.add_event('Starting data transformation')

            logger.info(f'Transforming data with type: {transform_type}')

            # Perform transformation
            with tracer.start_as_current_span('apply-transformation') as transform_span:
                if transform_type == 'uppercase' and isinstance(input_data, str):
                    result = input_data.upper()
                elif transform_type == 'lowercase' and isinstance(input_data, str):
                    result = input_data.lower()
                elif transform_type == 'reverse' and isinstance(input_data, (str, list)):
                    result = input_data[::-1]
                elif transform_type == 'double' and isinstance(input_data, (int, float)):
                    result = input_data * 2
                else:
                    result = input_data

                transform_span.set_attribute('transform.success', True)

                # Simulate processing time
                time.sleep(random.uniform(0.05, 0.2))

            logger.info('Transformation completed successfully')

            return jsonify({
                'success': True,
                'original': input_data,
                'transformed': result,
                'transform_type': transform_type
            }), 200

        except Exception as e:
            span.record_exception(e)
            span.set_status(Status(StatusCode.ERROR, str(e)))
            logger.error(f'Error in transformation: {str(e)}', exc_info=True)

            return jsonify({
                'error': 'Transformation failed',
                'message': str(e)
            }), 500


@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors"""
    logger.warning(f'Route not found: {request.path}')
    return jsonify({'error': 'Not found'}), 404


@app.errorhandler(500)
def internal_error(error):
    """Handle 500 errors"""
    logger.error(f'Internal server error: {str(error)}')
    return jsonify({'error': 'Internal server error'}), 500


if __name__ == '__main__':
    port = int(os.getenv('PORT', 5000))
    logger.info(f'🚀 Data Processor Service starting on port {port}')
    logger.info(f'📈 Metrics and traces being sent to OpenTelemetry Collector')

    app.run(
        host='0.0.0.0',
        port=port,
        debug=False
    )
