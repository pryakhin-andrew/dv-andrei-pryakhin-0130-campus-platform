#!/usr/bin/env bash
# Shared helpers for the scripts on the MySQL VM. Sourced, not executed.

source /etc/default/campus-db

MYSQL_CNF=/root/.my.cnf
DB_USERS=(admin app_rw app_ro exporter)

ssm_secret() {
  aws ssm get-parameter --region "$AWS_REGION" --with-decryption \
    --name "/$PREFIX/$1" --query Parameter.Value --output text
}

mysql_root() {
  mysql --defaults-extra-file="$MYSQL_CNF" "$@"
}
