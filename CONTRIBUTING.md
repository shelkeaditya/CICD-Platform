# Contributing to CI/CD Platform

Thank you for considering a contribution! Here's how to get started.

## Setup

1. Fork the repository and clone your fork.
2. Create a virtual environment and install dependencies:
   ```bash
   python -m venv .venv
   source .venv/bin/activate
   pip install -r requirements-dev.txt
   ```
3. Install pre-commit hooks:
   ```bash
   pre-commit install
   ```

## Development Workflow

1. Create a feature branch: `git checkout -b feature/your-feature`
2. Make your changes.
3. Run tests: `make test`
4. Run linters: `make lint`
5. Run the full check: `make vet`
6. Commit with a conventional message: `feat: add health endpoint`
7. Push and open a pull request.

## Pull Request Guidelines

- Keep PRs small and focused.
- Add or update tests for any new functionality.
- Update documentation if user-facing behavior changes.
- Ensure all CI checks pass (lint, test, scan, deploy).
- Reference any related issues in the PR description.

## Releasing

Maintainers:
1. Bump the version in `helm/cicd-platform/Chart.yaml` and `Dockerfile`.
2. Create a GitHub release.
3. The CI pipeline builds and pushes the multi-arch image on push to `main`.

## Code of Conduct

Be respectful and inclusive. Follow the [Contributor Covenant](https://www.contributor-covenant.org/).