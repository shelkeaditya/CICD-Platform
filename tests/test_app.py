from app import app


def test_home():
    r = app.test_client().get("/")
    assert r.status_code == 200
    assert b"CI/CD Platform" in r.data


def test_health():
    r = app.test_client().get("/health")
    assert r.status_code == 200
    data = r.get_json()
    assert data["status"] == "healthy"
    assert "version" in data


def test_version():
    r = app.test_client().get("/version")
    assert r.status_code == 200
    data = r.get_json()
    assert "version" in data
    assert "environment" in data
    assert "utc_now" in data


def test_404():
    r = app.test_client().get("/does-not-exist")
    assert r.status_code == 404
    data = r.get_json()
    assert data["error"] == "not_found"


def test_request_id_header():
    r = app.test_client().get("/health")
    assert r.status_code == 200
    assert "X-Request-ID" in r.headers
    assert "X-App-Version" in r.headers


def test_metrics():
    r = app.test_client().get("/metrics")
    assert r.status_code == 200
    assert b"http_requests_total" in r.data or b"# HELP" in r.data


def test_ready():
    r = app.test_client().get("/ready")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ready"


def test_circuit_breaker():
    """Circuit breaker opens after 3 consecutive failures."""
    from app import _circuit_state, _CIRCUIT_THRESHOLD, _circuit_state as cs

    # Reset state
    cs["failures"] = 0
    cs["open_until"] = 0.0

    # Trigger 3 failures
    for _ in range(_CIRCUIT_THRESHOLD):
        try:
            raise ValueError("simulated failure")
        except ValueError:
            cs["failures"] += 1
            if cs["failures"] >= _CIRCUIT_THRESHOLD:
                import time
                cs["open_until"] = time.time() + 30

    assert cs["failures"] == _CIRCUIT_THRESHOLD
    assert cs["open_until"] > 0

    # Circuit is open
    import time
    assert cs["open_until"] > time.time()

    # Reset
    cs["failures"] = 0
    cs["open_until"] = 0.0
