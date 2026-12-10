# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions follow
[SemVer](https://semver.org/).

## [Unreleased]

### Added
- Cost table from the AWS Pricing API, Grafana and Prometheus links in the README.
- Demo video link, descriptions for all Terraform outputs, the reason for the log retention.

### Fixed
- `make cloud-down` deletes the EBS volumes left by the Prometheus and Loki PVCs.
- cd skips the image build when the SHA tag already exists in ECR, so a rerun after `make cloud-up` redeploys.
- ADR 0002 says that `make cloud-down` deletes the MySQL VM with its data and the restore comes from S3.

## [1.0.0] - 2026-12-08

### Added
- Zero-downtime rotation of the `app_rw` password through SSM, MySQL dual passwords and External Secrets.
- README with architecture, deploy from zero, rollback, operations and troubleshooting, four ADRs.

### Fixed
- uvicorn keeps idle connections longer than the ALB idle timeout, no more rare 502 under load.
- Two AWS Load Balancer Controller replicas, so a node drain does not stop target registration.
- Release waits for the SHA image from CD before promoting it.

## [0.2.0] - 2026-12-08

### Added
- App manifests: Deployment with probes, limits, topology spread and PodDisruptionBudget, Service, ALB Ingress, HPA at 70% CPU, staging and prod overlays.
- CD to staging on merge to `main` with the git SHA image tag, release to prod on `v*` tags behind the `production` environment, rollback workflow.

### Fixed
- PyMySQL bumped to 1.1.1 for CVE-2024-36039.
- Deploy role trusts the immutable GitHub OIDC subject.
- Overlay `version.env` files are tracked in git.

## [0.1.0] - 2026-12-08

### Added
- Lab equipment booking variant in the local config.
- Terraform base stack: VPC 10.172.0.0/16, public, private and db subnets, ECR, S3 with lifecycle, SSM placeholders, GitHub OIDC role.
- Ops scripts: backup, restore, healthcheck, MySQL VM bootstrap, secret seeding, password policy check.
- Terraform platform stack: NAT gateway, EKS with 2 nodes, MySQL 8.4 VM with password policy, roles and daily backups to S3.
- Add-ons: AWS Load Balancer Controller, External Secrets Operator, kube-prometheus-stack, Loki, Alloy, mysqld-exporter.
- Alert rules for error rate, p95 latency, MySQL down and pod restarts, Grafana dashboard.
- CI gates: lint, tests, gitleaks, pip-audit, Trivy image and config scans, password policy check.
