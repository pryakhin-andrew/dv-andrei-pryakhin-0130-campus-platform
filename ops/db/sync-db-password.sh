#!/usr/bin/env bash
# Applies the password stored in SSM to a MySQL user without downtime (MySQL dual passwords).
#   retain  - new password becomes primary, the old one keeps working
#   discard - the old password stops working
set -euo pipefail
source /usr/local/lib/campus-db/lib.sh

usage() {
  echo "Usage: $0 <user> <retain|discard>" >&2
  exit 2
}

[[ $# -eq 2 ]] || usage
user=$1
mode=$2
[[ " ${DB_USERS[*]} " == *" $user "* ]] || { echo "unknown user: $user" >&2; exit 2; }

case "$mode" in
  retain)
    pw=$(ssm_secret "db/$user")
    mysql_root <<SQL
ALTER USER '$user'@'$MYSQL_HOST_PATTERN' IDENTIFIED BY '$pw' RETAIN CURRENT PASSWORD;
SQL
    ;;
  discard)
    mysql_root -e "ALTER USER '$user'@'$MYSQL_HOST_PATTERN' DISCARD OLD PASSWORD;"
    ;;
  *)
    usage
    ;;
esac

echo "password of $user: $mode done"
