# 0003. Secrets in SSM Parameter Store, delivered by External Secrets Operator

Status: accepted

## Context

DB passwords, `SECRET_KEY` and the Grafana admin password must live in a cloud secret manager, never in git,
images, CI logs or committed Terraform state. The app reads secrets from files (`*_FILE`).

## Decision

- Terraform creates SSM `SecureString` parameters with a placeholder value and ignores later changes.
- `ops/seed-secrets.sh` generates real values that satisfy the policy (length, upper, lower, digit, symbol) and
  writes them to SSM. Terraform never sees them.
- External Secrets Operator (Pod Identity role limited to `/dv-andrei-pryakhin-0130/*`) syncs `app_rw` and
  `SECRET_KEY` into a Kubernetes Secret in each app namespace. The Deployment mounts it read-only, mode `0440`.
- The MySQL VM reads its passwords from SSM at boot with its instance role.
- Grafana and mysqld-exporter passwords are read by Terraform from SSM and passed as sensitive Helm values.
  Local state is not committed.

## Alternatives

- AWS Secrets Manager: built-in rotation, but $0.40 per secret per month. Parameter Store standard is free.
- A CI step that runs `kubectl create secret`: the secret would pass through the CI runner, and rotation would
  need a redeploy.

## Consequences

- Rotation (`ops/rotate-db-password.sh`) uses MySQL dual passwords: new value in SSM, MySQL accepts both, ESO
  re-syncs, pods restart, old password discarded. No downtime.
- The Grafana and exporter passwords end up in the local Terraform state, which is why the state is never committed.
