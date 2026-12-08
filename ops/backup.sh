#!/usr/bin/env bash
# Logical MySQL backup to S3. Runs on the DB VM from campus-backup.timer or by hand.
set -euo pipefail

usage() {
  echo "Usage: $0 [database]   (default: campus; needs BACKUP_BUCKET, reads /etc/default/campus-db if present)"
}

[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
[[ -f /etc/default/campus-db ]] && source /etc/default/campus-db

db=${1:-campus}
: "${BACKUP_BUCKET:?BACKUP_BUCKET is not set}"
mysql_cnf=${MYSQL_CNF:-/root/.my.cnf}

stamp=$(date -u +%Y%m%dT%H%M%SZ)
key="mysql/$db/$db-$stamp.sql.gz"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

mysqldump --defaults-extra-file="$mysql_cnf" --single-transaction --routines --triggers \
  --no-tablespaces --set-gtid-purged=OFF "$db" | gzip > "$tmp"

aws s3 cp "$tmp" "s3://$BACKUP_BUCKET/$key" --only-show-errors
echo "backup ok: s3://$BACKUP_BUCKET/$key ($(stat -c%s "$tmp") bytes)"
