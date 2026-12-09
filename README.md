# Lab Equipment Booking · dv-andrei-pryakhin-0130

Final project for CSS4003 DevOps 2. The `campus-app` FastAPI service from the course template, themed as a
**lab equipment booking** service, running on a production-shaped AWS platform: Terraform, EKS, a self-hosted
MySQL VM, secrets in SSM Parameter Store, CI/CD with security gates, Prometheus, Grafana, Loki and Alloy.

Demo video (3-5 min, no voice): https://drive.google.com/file/d/1uazFuJdbyL-yYj5iuGHhdMCBfRgu-YYz/view?usp=sharing

## Variant

| Field | Value | Where |
|---|---|---|
| theme | Lab equipment booking | `k8s/base/kustomization.yaml` (APP_NAME), `ops/seed-data.sh` |
| resource_prefix | `dv-andrei-pryakhin-0130` | every AWS and Kubernetes name, `Project` tag |
| vpc_cidr | `10.172.0.0/16` | `infra/terraform/base/terraform.tfvars` |
| db_engine | mysql 8.4 LTS | `ops/db/bootstrap.sh` |
| clickhouse_required | no | |
| cluster | managed-k8s-if-credits → Amazon EKS | `infra/terraform/platform/eks.tf` |
| logging_stack | loki-alloy | `infra/terraform/platform/addons.tf` |
| password_min_length | 12 | `infra/terraform/platform/terraform.tfvars`, app config, CI |
| password_require_symbol | yes | same |
| hpa_cpu_target | 70 % | `k8s/base/hpa.yaml` |
| alert_error_rate_pct | 4 % | `infra/terraform/platform/terraform.tfvars` → PrometheusRule |
| alert_p95_ms | 500 ms | same |
| backup_cron_utc | `3 5 * * *` | systemd timer `OnCalendar=*-*-* 05:03:00 UTC` |
| backup_retention_days | 30 | S3 lifecycle in `infra/terraform/base/s3.tf` |

## Architecture

```mermaid
flowchart LR
  user((Users)) -->|HTTP 80| alb[ALB<br/>public subnets]
  subgraph vpc[VPC 10.172.0.0/16 · us-east-1a / us-east-1b]
    alb --> pods
    subgraph eks[EKS dv-andrei-pryakhin-0130-eks · private subnets]
      pods[campus-app pods<br/>prod + staging, HPA 70%]
      mon[Prometheus · Grafana · Alertmanager<br/>Loki · Alloy · mysqld-exporter]
      eso[External Secrets Operator]
    end
    pods -->|3306| db[(MySQL 8.4 VM<br/>db subnet, no public IP)]
    mon --> db
    nat[NAT gateway] --- eks
  end
  eso -->|Pod Identity| ssm[SSM Parameter Store]
  pods -->|Pod Identity| s3u[S3 uploads]
  db -->|instance role| s3b[S3 backups · 30 days]
  gh[GitHub Actions] -->|OIDC role| ecr[ECR]
  gh -->|kubectl, namespace scoped| eks
```

- Only the ALB is reachable from the internet. Nodes, pods and MySQL live in private subnets and reach the internet
  through one NAT gateway.
- No cloud keys anywhere: nodes and the DB VM use instance roles, pods use EKS Pod Identity, CI uses GitHub OIDC.
- The DB VM has no SSH. Shell access is through SSM Session Manager.

## Repository layout

```
app/                       the service (unchanged template code)
infra/terraform/base       VPC, subnets, ECR, S3 buckets, SSM placeholders, GitHub OIDC role (always on, almost free)
infra/terraform/platform   NAT, EKS, node group, MySQL VM, Helm add-ons (created per work session)
k8s/base, k8s/overlays     the app: Deployment, Service, HPA, Ingress (prod), Kustomize overlays staging / prod
k8s/platform               Helm chart: ClusterSecretStore, ExternalSecrets, alert rules, ServiceMonitor, dashboard
ops/                       backup, restore, healthcheck, secrets seeding, password rotation, demo data
ops/db/                    MySQL VM bootstrap (cloud-init) and password sync
.github/workflows          ci (PR gates), cd (main → staging), release (tag → prod with approval), rollback
docs/adr                   architecture decision records
```

## Deploy from zero

Tools: Terraform ≥ 1.10, AWS CLI v2 with the Session Manager plugin, kubectl, gh.

```bash
make base          # VPC, ECR, buckets, SSM placeholders, OIDC role
make secrets       # generate passwords that match the policy and put them into SSM
make gh-vars       # AWS_ROLE_ARN and ECR_REPOSITORY as GitHub Actions variables
make cloud-up      # NAT, EKS, nodes, MySQL VM, add-ons; sets CLUSTER_UP=true
gh workflow run cd # build, push and deploy main to staging
git tag v1.0.0 && git push origin v1.0.0   # release to prod, approve in GitHub
```

The ALB address: `kubectl -n dv-andrei-pryakhin-0130-prod get ingress`.

Stop paying when not working: `make cloud-down`. Everything: `make destroy-all`.

## Rollback

- One workflow run: **Actions → rollback → Run workflow**, choose `prod` and a previous tag.
- Or one command: `kubectl -n dv-andrei-pryakhin-0130-prod rollout undo deployment dv-andrei-pryakhin-0130-campus-app`.

## Operations

| Task | Command |
|---|---|
| Health check | `ops/healthcheck.sh http://<alb-dns>` |
| Demo data | `ops/seed-data.sh http://<alb-dns>` |
| Shell on the DB VM | `aws ssm start-session --target $(terraform -chdir=infra/terraform/platform output -raw db_instance_id)` |
| Backup now (on the VM) | `sudo systemctl start campus-backup.service && journalctl -u campus-backup -n 5` |
| Backup schedule | `systemctl list-timers campus-backup.timer` |
| Restore latest (on the VM) | `sudo /usr/local/bin/restore.sh latest campus` |
| Rotate app_rw password | `ops/rotate-db-password.sh` |
| Grafana | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80`, dashboard http://localhost:3000/d/campus-app |
| Prometheus | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090`, alerts http://localhost:9090/alerts |

Logs of one request in Grafana Explore (Loki):

```logql
{namespace="dv-andrei-pryakhin-0130-prod"} | json | request_id="<id from the x-request-id header>"
```

Loki keeps logs for 7 days (`retention_period: 168h`), Prometheus keeps metrics for 7 days. A week covers the time between
work sessions and is enough to investigate an incident, while the logs fit on a 5 GiB gp3 volume that costs $0.40 a month.
The whole cluster is destroyed between sessions anyway, so longer retention would only add storage cost.

## Troubleshooting

| Symptom | Where to look |
|---|---|
| Site returns 503 | `kubectl -n <ns> get pods`, `kubectl -n <ns> describe pod <pod>`, ALB target health in the console |
| Pod not ready | `kubectl -n <ns> logs <pod>`, `curl` `/readyz` through `kubectl port-forward`, it shows which check fails |
| Secret missing | `kubectl -n <ns> get externalsecret`, `kubectl -n external-secrets logs deploy/external-secrets` |
| Database errors | on the VM: `systemctl status mysqld`, `journalctl -u mysqld`, `ss -tulpn \| grep 3306`, `/var/log/db-bootstrap.log` |
| Backup failed | `journalctl -u campus-backup`, `aws s3 ls s3://dv-andrei-pryakhin-0130-backups/mysql/campus/` |
| Deploy job failed | the `rollout status` step output, then `kubectl -n <ns> rollout history deployment <name>` |

## Decisions

See [docs/adr](docs/adr): EKS, MySQL on a VM, secrets delivery, backup strategy.

## Cost

On-demand prices for us-east-1 from the AWS Pricing API, 730 hours a month, platform up.

| Resource | Qty | $/h | $/month |
|---|---|---|---|
| EKS control plane | 1 | 0.1000 | 73.00 |
| EC2 t3.large, EKS nodes | 2 | 0.1664 | 121.47 |
| NAT Gateway | 1 | 0.0450 | 32.85 |
| ALB with about 1 LCU | 1 | 0.0305 | 22.27 |
| EC2 t4g.small, MySQL VM | 1 | 0.0168 | 12.26 |
| Public IPv4, ALB × 2 and NAT | 3 | 0.0150 | 10.95 |
| EBS gp3 | 95 GB | 0.0104 | 7.60 |
| ECR, S3, SSM | small | | 0.15 |
| **Total** | | **0.38** | **about 280** |

NAT data processing, $0.045/GB, comes on top. The platform is created only for work sessions with
`make cloud-up` and removed with `make cloud-down`, so a week of work costs about $10.
The base stack alone costs cents per month.

## Run locally

```bash
cp .env.example .env
docker compose --profile mysql up --build
make venv && make test && make lint
```
