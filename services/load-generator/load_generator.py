#!/usr/bin/env python3
"""
Load Generator for APM Demo
Generates realistic traffic to test the monitoring stack
"""

import os
import time
import random
import logging
import requests
from datetime import datetime
from concurrent.futures import ThreadPoolExecutor, as_completed

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

API_URL = os.getenv('API_URL', 'http://localhost:3000')
REQUEST_INTERVAL = float(os.getenv('REQUEST_INTERVAL', '2'))
CONCURRENT_USERS = int(os.getenv('CONCURRENT_USERS', '3'))

# Endpoint definitions with weights for realistic distribution
ENDPOINTS = [
    {'path': '/', 'method': 'GET', 'weight': 5},
    {'path': '/health', 'method': 'GET', 'weight': 10},
    {'path': '/users', 'method': 'GET', 'weight': 20},
    {'path': '/users/1', 'method': 'GET', 'weight': 15},
    {'path': '/users/2', 'method': 'GET', 'weight': 15},
    {'path': '/users/3', 'method': 'GET', 'weight': 10},
    {'path': '/users/999', 'method': 'GET', 'weight': 3},  # Will cause 404
    {'path': '/slow', 'method': 'GET', 'weight': 5},
    {'path': '/error', 'method': 'GET', 'weight': 2},  # Will cause 500
    {
        'path': '/process',
        'method': 'POST',
        'weight': 15,
        'body': {'data': ['item1', 'item2', 'item3']}
    },
]


class LoadGenerator:
    def __init__(self, api_url, request_interval, concurrent_users):
        self.api_url = api_url
        self.request_interval = request_interval
        self.concurrent_users = concurrent_users
        self.stats = {
            'total_requests': 0,
            'successful_requests': 0,
            'failed_requests': 0,
            'errors': {}
        }

    def make_request(self, endpoint):
        """Make a single HTTP request"""
        url = f"{self.api_url}{endpoint['path']}"
        method = endpoint['method']
        body = endpoint.get('body')

        try:
            start_time = time.time()

            if method == 'GET':
                response = requests.get(url, timeout=10)
            elif method == 'POST':
                response = requests.post(url, json=body, timeout=10)
            else:
                logger.warning(f"Unsupported method: {method}")
                return

            duration = (time.time() - start_time) * 1000

            self.stats['total_requests'] += 1

            if response.status_code < 400:
                self.stats['successful_requests'] += 1
                logger.info(
                    f"✅ {method} {endpoint['path']} - "
                    f"Status: {response.status_code} - "
                    f"Duration: {duration:.2f}ms"
                )
            else:
                self.stats['failed_requests'] += 1
                logger.warning(
                    f"⚠️  {method} {endpoint['path']} - "
                    f"Status: {response.status_code} - "
                    f"Duration: {duration:.2f}ms"
                )

        except requests.exceptions.Timeout:
            self.stats['failed_requests'] += 1
            self.stats['errors']['timeout'] = self.stats['errors'].get('timeout', 0) + 1
            logger.error(f"❌ {method} {endpoint['path']} - Timeout")

        except requests.exceptions.ConnectionError:
            self.stats['failed_requests'] += 1
            self.stats['errors']['connection'] = self.stats['errors'].get('connection', 0) + 1
            logger.error(f"❌ {method} {endpoint['path']} - Connection Error")

        except Exception as e:
            self.stats['failed_requests'] += 1
            self.stats['errors']['other'] = self.stats['errors'].get('other', 0) + 1
            logger.error(f"❌ {method} {endpoint['path']} - Error: {str(e)}")

    def select_endpoint(self):
        """Select an endpoint based on weights"""
        weights = [e['weight'] for e in ENDPOINTS]
        return random.choices(ENDPOINTS, weights=weights)[0]

    def user_session(self, user_id):
        """Simulate a user session"""
        logger.info(f"👤 User {user_id} session started")

        while True:
            endpoint = self.select_endpoint()
            self.make_request(endpoint)

            # Random delay between requests
            delay = random.uniform(
                self.request_interval * 0.5,
                self.request_interval * 1.5
            )
            time.sleep(delay)

    def print_stats(self):
        """Print statistics"""
        total = self.stats['total_requests']
        successful = self.stats['successful_requests']
        failed = self.stats['failed_requests']

        if total > 0:
            success_rate = (successful / total) * 100
        else:
            success_rate = 0

        logger.info("\n" + "=" * 60)
        logger.info("📊 Load Generator Statistics")
        logger.info("=" * 60)
        logger.info(f"Total Requests:      {total}")
        logger.info(f"Successful:          {successful}")
        logger.info(f"Failed:              {failed}")
        logger.info(f"Success Rate:        {success_rate:.2f}%")

        if self.stats['errors']:
            logger.info("\nError Breakdown:")
            for error_type, count in self.stats['errors'].items():
                logger.info(f"  {error_type}: {count}")

        logger.info("=" * 60 + "\n")

    def run(self):
        """Run the load generator"""
        logger.info("🚀 Starting Load Generator")
        logger.info(f"📍 Target API: {self.api_url}")
        logger.info(f"👥 Concurrent Users: {self.concurrent_users}")
        logger.info(f"⏱️  Request Interval: {self.request_interval}s")
        logger.info("")

        # Wait for API to be ready
        logger.info("⏳ Waiting for API to be ready...")
        max_retries = 30
        for i in range(max_retries):
            try:
                response = requests.get(f"{self.api_url}/health", timeout=2)
                if response.status_code == 200:
                    logger.info("✅ API is ready!")
                    break
            except Exception:
                if i < max_retries - 1:
                    logger.info(f"Retrying... ({i + 1}/{max_retries})")
                    time.sleep(2)
                else:
                    logger.error("❌ API not available after maximum retries")
                    return

        time.sleep(2)

        # Start concurrent user sessions
        try:
            with ThreadPoolExecutor(max_workers=self.concurrent_users) as executor:
                futures = [
                    executor.submit(self.user_session, i)
                    for i in range(self.concurrent_users)
                ]

                # Print stats every 30 seconds
                last_stats_time = time.time()
                while True:
                    time.sleep(1)
                    if time.time() - last_stats_time >= 30:
                        self.print_stats()
                        last_stats_time = time.time()

        except KeyboardInterrupt:
            logger.info("\n⏹️  Stopping load generator...")
            self.print_stats()


if __name__ == '__main__':
    generator = LoadGenerator(
        api_url=API_URL,
        request_interval=REQUEST_INTERVAL,
        concurrent_users=CONCURRENT_USERS
    )
    generator.run()
