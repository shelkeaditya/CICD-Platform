# Security Policy

## Supported Versions

| Version | Supported          |
|---------|--------------------|
| 1.0.x   | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

Please disclose security vulnerabilities responsibly. Do not create a public GitHub issue for security issues.

1. Email the maintainer at the address in the repository profile.
2. Include a description of the issue, steps to reproduce, and potential impact.
3. Allow up to 7 days for an initial response.
4. We will work with you on a fix and coordinated disclosure timeline.

## Security Features

- **Non-root containers** — Application runs as UID 10001 with `readOnlyRootFilesystem: true`
- **Dropped capabilities** — All Linux capabilities dropped (`CAP_DROP_ALL`)
- **No new privileges** — `no-new-privileges: true` set in Docker and Kubernetes
- **Network policies** — Ingress/egress traffic restricted to required ports only (5000, DNS 53, HTTPS 443)
- **Pod Disruption Budgets** — Minimum 1 pod available during voluntary disruptions
- **Image scanning** — Trivy scans on every build, fails on HIGH/CRITICAL vulnerabilities
- **SAST/DAST** — Bandit and Safety scans on pull requests, results uploaded to GitHub Security
- **Secrets management** — No long-lived AWS keys; GitHub Actions uses OIDC. Discord webhook stored in AWS SSM Parameter Store (SecureString)
- **Read-only root filesystem** — Container rootfs is read-only; only `/tmp` is writable via `emptyDir`
- **Circuit breaker** — External calls (Discord webhook) protected by circuit breaker with exponential backoff

## Dependency Management

- Dependabot checks weekly for GitHub Actions, pip, and Docker updates
- `safety` scans Python dependencies for known vulnerabilities
- `bandit` scans Python code for security issues
- `hadolint` lints Dockerfile for best practices

## Supply Chain

- Multi-arch container images built with Docker Buildx and pushed to GHCR
- SBOM and image metadata via OCI labels
- Terraform state stored in S3 with encryption and DynamoDB locking