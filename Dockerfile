# ============================================================
# Build stage — compile/install dependencies only
# ============================================================
FROM python:3.12-slim AS builder

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /build

# Install build dependencies for any wheel that needs compilation
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        libffi-dev \
        libssl-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --user --no-cache-dir -r requirements.txt

# ============================================================
# Runtime stage — minimal, non-root, read-only rootfs
# ============================================================
FROM python:3.12-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 \
    PATH=/home/appuser/.local/bin:$PATH \
    APP_VERSION=dev

WORKDIR /app

# Patch base image OS packages to resolve known vulnerabilities
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

# Non-root system user (matches k8s runAsUser: 10001)
RUN groupadd --system --gid 10001 appuser \
    && useradd --system --uid 10001 --gid appuser --home /home/appuser appuser

# Copy only installed packages from builder
COPY --from=builder /root/.local /home/appuser/.local

COPY app.py .

# Drop privileges
USER 10001

EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD python -c "import urllib.request as u; u.urlopen('http://127.0.0.1:5000/health')" || exit 1

# Metadata for image scanners
LABEL org.opencontainers.image.title="cicd-platform" \
      org.opencontainers.image.description="CI/CD Platform Flask application" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.vendor="cicd-platform"

CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--threads", "4", "--timeout", "30", "app:app"]
