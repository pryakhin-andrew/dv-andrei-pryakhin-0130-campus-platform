# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions follow
[SemVer](https://semver.org/).

## [0.1.0] - 2026-12-08

### Added
- Lab equipment booking variant in the local config.
- Terraform base stack: VPC 10.172.0.0/16, public, private and db subnets, ECR, S3 with lifecycle, SSM placeholders, GitHub OIDC role.
- Ops scripts: backup, restore, healthcheck, MySQL VM bootstrap, secret seeding, password policy check.
- Terraform platform stack: NAT gateway, EKS with 2 nodes, MySQL 8.4 VM with password policy, roles and daily backups to S3.
- Add-ons: AWS Load Balancer Controller, External Secrets Operator, kube-prometheus-stack, Loki, Alloy, mysqld-exporter.
- Alert rules for error rate, p95 latency, MySQL down and pod restarts, Grafana dashboard.
- CI gates: lint, tests, gitleaks, pip-audit, Trivy image and config scans, password policy check.
