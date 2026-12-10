# 0002. Self-hosted MySQL on a dedicated VM

Status: accepted

## Context

Managed databases are not allowed. The database must stay in the private part of the network and must not be
reachable from the internet. The variant engine is MySQL.

## Decision

Run MySQL 8.4 LTS on one `t4g.small` EC2 instance in a dedicated private subnet with a fixed IP `10.172.200.10`.
Data lives on a separate encrypted EBS volume mounted at `/var/lib/mysql`. The VM is configured only by cloud-init
(`ops/db/bootstrap.sh`): MySQL install, `validate_password` policy, users and grants, backup timer.
The security group allows port 3306 only from the EKS cluster security group. There is no SSH, access is through
SSM Session Manager.

Users: `admin` (all on the app schemas), `app_rw` (DML plus CREATE/ALTER/INDEX because the app creates its table
at startup, no DROP), `app_ro` (SELECT, used by Grafana), `exporter` (metrics only).

## Alternatives

- StatefulSet with a PVC inside the cluster: simpler networking, but the DB would depend on pod scheduling and node
  drains, and backups would need an extra image with `mysqldump` and the AWS CLI.
- Amazon RDS: not allowed by the assignment.

## Consequences

- Patching, backups and failover are my job. There is no replica, so a VM failure means restore from the last backup.
- `make cloud-down` deletes the VM and its data volume. After `make cloud-up` the data is restored from the latest S3
  backup with `restore.sh latest campus` on the VM.
- `t4g.small` is free until 31 Dec 2026, so the database costs nothing while it runs.
- Staging and prod share the VM but use separate schemas (`campus_staging`, `campus`).
