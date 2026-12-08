# 0004. Daily logical backups to S3 with a 30 day lifecycle

Status: accepted

## Context

The variant asks for backups on `3 5 * * *` UTC, kept for 30 days, in object storage, plus a tested restore.

## Decision

A systemd timer on the MySQL VM (`OnCalendar=*-*-* 05:03:00 UTC`, `Persistent=true`) runs `ops/backup.sh`:
`mysqldump --single-transaction` of the `campus` schema, gzip, upload to
`s3://dv-andrei-pryakhin-0130-backups/mysql/campus/`. The bucket has versioning, SSE-S3, Block Public Access and a
lifecycle rule that expires objects after 30 days. `ops/restore.sh latest <db>` restores the newest backup into any
database. The VM role can only read and write `mysql/*` in that bucket.

## Alternatives

- Kubernetes CronJob: keeps everything in the cluster, but needs an image with `mysqldump` and AWS CLI and a
  network path to the VM. The timer runs next to the data and uses the VM role.
- EBS snapshots: fast, but restore means a new volume and a VM restart, and they do not help to restore one table.

## Consequences

- Up to 24 hours of data can be lost (RPO 24h). Enough for a booking demo, not for a real production system.
- `Persistent=true` runs a missed backup after the VM was off at 05:03.
- The platform is destroyed between sessions, so the scheduled run is shown with `systemctl list-timers` and a
  manual `systemctl start campus-backup.service`.
