# CI/CD Platform

A small, working CI/CD platform: a Flask app is tested, scanned, containerised and deployed to a **k3s** cluster by **GitHub Actions**, with AWS free-tier services (provisioned by **Terraform**) handling auth, alerts and cost control.

## Architecture

```text
 git push ─► GitHub Actions
               ├─ test (pytest)
               ├─ hadolint + Trivy (fails on HIGH/CRITICAL)
               ├─ build multi-arch image ─► GHCR
               └─ deploy ─► k3s (Oracle A1, ARM64) ─ Traefik ingress ─► app
                    │
                    └─ OIDC ─► AWS IAM role ─► SNS ─► Lambda ─► Discord
                                        AWS Budgets ─► SNS (cost alerts)
```

## What's in the repo

| Path | Purpose |
|---|---|
| `app.py`, `tests/` | Flask app (`/`, `/health`) and pytest tests |
| `Dockerfile` | Non-root, gunicorn, healthcheck |
| `k8s/` | Namespace, Deployment (probes, limits, rolling update), Service, Traefik Ingress |
| `scripts/install-k3s.sh` | Installs k3s and generates the kubeconfig for CI |
| `.github/workflows/ci-cd.yml` | Test → scan → push → deploy → notify |
| `terraform/aws/` | GitHub OIDC role, SNS topic, Lambda→Discord notifier, AWS Budget |

## AWS services used (all within always-free limits)

| Service | Used for | Free limit |
|---|---|---|
| IAM (OIDC) | Keyless auth from GitHub Actions | Free |
| SNS | Alert topic | 1M publishes/month |
| Lambda | Forward alerts to Discord | 1M requests/month |
| Systems Manager Parameter Store | Discord webhook secret | Free (standard parameters) |
| CloudWatch Logs | Lambda logs (7-day retention) | 5 GB ingestion/month |
| AWS Budgets | Monthly cost alert | Free for the first budgets |

Check current limits: <https://aws.amazon.com/free/>. Accounts created after 15 July 2025 get credits plus a 6-month Free plan; always-free services stay free on both plans.

## Setup

1. **Server**: on the instance, run `./scripts/install-k3s.sh <PUBLIC_IP>`. Open TCP 80, 443, 6443 in the OCI security list.
2. **DNS**: point `cicd.shelkeaditya.dpdns.org` (or change `k8s/ingress.yaml`) at the server.
3. **GitHub secrets/vars** (Settings → Secrets and variables → Actions):
   - secret `KUBECONFIG_B64` = contents of `~/kubeconfig.b64`
   - create an environment named `production`
   - make the GHCR package public after the first push (so k3s can pull without a pull secret)
4. **AWS**:
   ```bash
   cd terraform/aws
   cp terraform.tfvars.example terraform.tfvars   # set alert_email
   terraform init && terraform apply
   aws ssm put-parameter --name /cicd-platform/discord-webhook \
     --type SecureString --value '<discord-webhook-url>'
   ```
   Then set repo variables `AWS_ROLE_ARN`, `SNS_TOPIC_ARN` (from `terraform output`) and optionally `AWS_REGION`.
5. Push to `main`.

## Local

```bash
pip install -r requirements-dev.txt
pytest -q
docker build -t cicd-platform . && docker run -p 5000:5000 cicd-platform
```

## Roadmap

- Terraform for the Oracle instance (OCI provider) and remote state in S3 + DynamoDB
- Prometheus + Grafana on k3s, alerts to the same SNS topic
- Helm chart / Argo CD (GitOps)
- Staging environment and canary deploys
