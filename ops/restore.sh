#!/usr/bin/env bash
# Restores a logical backup from S3 into a database. Runs on the DB VM.
set -euo pipefail

usage() {
  cat <<EOF
Usage: $0 <latest|s3-key> [target-db] [source-db]
  latest      newest backup of source-db (default: campus)
  s3-key      e.g. mysql/campus/campus-20261210T050300Z.sql.gz
  target-db   database to restore into (default: campus), created if missing
EOF
}

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }
[[ -f /etc/default/campus-db ]] && source /etc/default/campus-db

: "${BACKUP_BUCKET:?BACKUP_BUCKET is not set}"
target=${2:-campus}
source_db=${3:-campus}
mysql_cnf=${MYSQL_CNF:-/root/.my.cnf}

key=$1
if [[ "$key" == "latest" ]]; then
  key=$(aws s3api list-objects-v2 --bucket "$BACKUP_BUCKET" --prefix "mysql/$source_db/" \
    --query 'sort_by(Contents, &LastModified)[-1].Key' --output text)
  [[ -n "$key" && "$key" != "None" ]] || { echo "no backups found in s3://$BACKUP_BUCKET/mysql/$source_db/" >&2; exit 1; }
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
SECONDS=0

aws s3 cp "s3://$BACKUP_BUCKET/$key" "$tmp" --only-show-errors
mysql --defaults-extra-file="$mysql_cnf" -e "CREATE DATABASE IF NOT EXISTS \`$target\`"
gunzip -c "$tmp" | mysql --defaults-extra-file="$mysql_cnf" "$target"

echo "restore ok: s3://$BACKUP_BUCKET/$key -> $target in ${SECONDS}s"
