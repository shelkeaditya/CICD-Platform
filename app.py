import logging
import os
import time
import uuid
from datetime import datetime, timezone
from functools import wraps

from flask import Flask, jsonify, request
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST
from flasgger import Swagger

app = Flask(__name__)
VERSION = os.getenv("APP_VERSION", "dev")
ENVIRONMENT = os.getenv("ENVIRONMENT", "development")

# Swagger / OpenAPI documentation
swagger_config = {
    "headers": [],
    "specs": [
        {
            "endpoint": "apispec",
            "route": "/apispec.json",
            "rule_filter": lambda rule: True,
            "model_filter": lambda tag: True,
        }
    ],
    "static_url_path": "/flasgger_static",
    "swagger_ui": True,
    "specs_route": "/docs",
}
swagger = Swagger(app, config=swagger_config)

template = {
    "swagger": "2.0",
    "info": {
        "title": "CI/CD Platform API",
        "description": "A small CI/CD platform Flask application with health, version, metrics, and readiness endpoints.",
        "version": VERSION,
        "contact": {"name": "shelkeaditya"},
    },
    "host": "localhost:5000",
    "basePath": "/",
    "schemes": ["http"],
    "consumes": ["application/json"],
    "produces": ["application/json"],
}
swagger.template = template
# Prometheus metricsREQUEST_COUNT = Counter(    "http_requests_total",    "Total HTTP requests",    ["method", "endpoint", "code"],)REQUEST_LATENCY = Histogram(    "http_request_duration_seconds",    "HTTP request latency in seconds",    ["method", "endpoint"],)
# Circuit breaker state for external calls (e.g., Discord webhook)
_circuit_state = {"failures": 0, "last_failure": 0.0, "open_until": 0.0}
_CIRCUIT_THRESHOLD = 3
_CIRCUIT_TIMEOUT = 30.0  # seconds


def circuit_breaker(func):
    @wraps(func)
    def wrapper(*args, **kwargs):
        now = time.time()
        if _circuit_state["open_until"] > now:
            raise RuntimeError("circuit breaker open")
        try:
            result = func(*args, **kwargs)
            _circuit_state["failures"] = 0
            return result
        except Exception:
            _circuit_state["failures"] += 1
            _circuit_state["last_failure"] = now
            if _circuit_state["failures"] >= _CIRCUIT_THRESHOLD:
                _circuit_state["open_until"] = now + _CIRCUIT_TIMEOUT
            raise
    return wrapper


# Structured JSON-style logging (key=value) for easy parsing in log aggregators
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
    datefmt="%Y-%m-%dT%H:%M:%S%z",
)
logger = logging.getLogger("cicd-platform")


@app.before_request
def inject_request_id():
    request.id = str(uuid.uuid4())
    request.start_time = time.time()
    logger.info(
        "req_id=%s method=%s path=%s remote=%s",
        request.id,
        request.method,
        request.path,
        request.remote_addr,
    )


@app.after_request
def record_metrics_and_headers(response):
    # Record Prometheus metrics
    try:
        endpoint = request.endpoint or "unknown"
        REQUEST_COUNT.labels(method=request.method, endpoint=endpoint, code=response.status_code).inc()
        REQUEST_LATENCY.labels(method=request.method, endpoint=endpoint).observe(time.time() - getattr(request, "start_time", time.time()))
    except Exception:
        pass  # never break a response because of metrics

    response.headers["X-Request-ID"] = getattr(request, "id", "")
    response.headers["X-App-Version"] = VERSION
    response.headers["X-Environment"] = ENVIRONMENT
    return response


@app.route("/")
def home():
    return f"CI/CD Platform running (version: {VERSION})"


@app.route("/health")
def health():
    return jsonify({"status": "healthy", "version": VERSION, "environment": ENVIRONMENT})


@app.route("/version")
def version():
    return jsonify({"version": VERSION, "environment": ENVIRONMENT, "utc_now": datetime.now(timezone.utc).isoformat()})


@app.route("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}


@app.route("/ready")
def ready():
    """Kubernetes readiness probe endpoint — lightweight check."""
    return jsonify({"status": "ready"}), 200


@app.errorhandler(404)
def not_found(error):
    logger.warning("req_id=%s status=404 path=%s", getattr(request, "id", ""), request.path)
    return jsonify({"error": "not_found", "message": "The requested resource was not found"}), 404


@app.errorhandler(500)
def internal_error(error):
    logger.exception("req_id=%s status=500 path=%s", getattr(request, "id", ""), request.path)
    return jsonify({"error": "internal_error", "message": "An unexpected error occurred"}), 500


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
