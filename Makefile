.PHONY: help test lint build run scan clean fmt vet compose-up compose-down health pre-commit-install

APP_VERSION ?= dev
IMAGE ?= cicd-platform:local

help: ## Show this help message
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

install-dev: ## Install development dependencies
	pip install -r requirements-dev.txt

test: ## Run unit tests
	pytest -q --cov=app --cov-report=term-missing

lint: ## Run security linters
	bandit -r app.py
	safety check

scan: ## Run Trivy image scan (requires Docker)
	docker build -t $(IMAGE) --build-arg APP_VERSION=$(APP_VERSION) .
	trivy image --severity HIGH,CRITICAL --exit-code 1 $(IMAGE)

build: ## Build the Docker image locally
	docker build -t $(IMAGE) --build-arg APP_VERSION=$(APP_VERSION) .

run: ## Run the app locally with Docker
	docker run --rm -p 5000:5000 -e APP_VERSION=$(APP_VERSION) $(IMAGE)

run-dev: ## Run the app locally with Flask dev server
	APP_VERSION=$(APP_VERSION) ENVIRONMENT=development python app.py

compose-up: ## Start full local stack with Docker Compose
	docker compose up -d

compose-down: ## Stop local stack
	docker compose down

health: ## Run local health check
	./scripts/health-check.sh

clean: ## Remove local build artifacts
	rm -rf .pytest_cache __pycache__ *.pyc .coverage htmlcov bandit-report.json safety-report.json trivy-results.sarif
	find . -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true

fmt: ## Format Python code
	python -m black app.py tests/ 2>/dev/null || echo "black not installed; run: pip install black"

vet: lint test ## Run linters and tests (alias for CI sanity check)

pre-commit-install: ## Install pre-commit hooks
	pre-commit install
