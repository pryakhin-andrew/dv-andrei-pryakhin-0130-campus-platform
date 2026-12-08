#!/usr/bin/env bash
# Runs once at first boot from cloud-init. Safe to run again: every step is idempotent.
set -euo pipefail
source /usr/local/lib/campus-db/lib.sh

mount_data_disk() {
  for _ in $(seq 1 60); do
    [[ -e "$DATA_DEVICE" ]] && break
    sleep 5
  done
  [[ -e "$DATA_DEVICE" ]] || { echo "data disk $DATA_DEVICE is not attached" >&2; exit 1; }

  blkid "$DATA_DEVICE" >/dev/null || mkfs.xfs -q "$DATA_DEVICE"
  mkdir -p /var/lib/mysql
  grep -q "$DATA_DEVICE" /etc/fstab || echo "$DATA_DEVICE /var/lib/mysql xfs defaults,nofail 0 2" >> /etc/fstab
  mountpoint -q /var/lib/mysql || mount /var/lib/mysql
}

install_mysql() {
  rpm -q mysql-community-server >/dev/null 2>&1 && return
  rpm --import https://repo.mysql.com/RPM-GPG-KEY-mysql-2023
  cat > /etc/yum.repos.d/mysql-8.4-community.repo <<'EOF'
[mysql84-community]
name=MySQL 8.4 LTS Community Server
baseurl=https://repo.mysql.com/yum/mysql-8.4-community/el/9/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://repo.mysql.com/RPM-GPG-KEY-mysql-2023
EOF
  dnf install -y mysql-community-server
}

configure_mysql() {
  cat > /etc/my.cnf.d/campus.cnf <<'EOF'
[mysqld]
bind-address = 0.0.0.0
max_connections = 200
innodb_buffer_pool_size = 512M
binlog_expire_logs_seconds = 604800
EOF
  chown mysql:mysql /var/lib/mysql
  systemctl enable --now mysqld
}

set_root_password() {
  [[ -f "$MYSQL_CNF" ]] && return
  local root_pw tmp_pw
  root_pw=$(ssm_secret db/root)
  tmp_pw=$(grep 'temporary password' /var/log/mysqld.log | tail -1 | awk '{print $NF}')
  MYSQL_PWD="$tmp_pw" mysql --connect-expired-password -uroot <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED BY '$root_pw';
SQL
  install -m 0600 /dev/null "$MYSQL_CNF"
  printf '[client]\nuser=root\npassword="%s"\n' "$root_pw" > "$MYSQL_CNF"
}

enforce_password_policy() {
  local installed
  installed=$(mysql_root -Nse "SELECT COUNT(*) FROM mysql.component WHERE component_urn = 'file://component_validate_password'")
  [[ "$installed" == "1" ]] || mysql_root -e "INSTALL COMPONENT 'file://component_validate_password'"

  mysql_root <<SQL
SET PERSIST validate_password.policy = 'MEDIUM';
SET PERSIST validate_password.length = $PASSWORD_MIN_LENGTH;
SET PERSIST validate_password.special_char_count = $PASSWORD_SPECIAL_CHARS;
SQL
}

create_users_and_grants() {
  local user pw
  for user in "${DB_USERS[@]}"; do
    pw=$(ssm_secret "db/$user")
    mysql_root <<SQL
CREATE USER IF NOT EXISTS '$user'@'$MYSQL_HOST_PATTERN' IDENTIFIED BY '$pw';
ALTER USER '$user'@'$MYSQL_HOST_PATTERN' IDENTIFIED BY '$pw';
SQL
  done

  mysql_root <<SQL
CREATE DATABASE IF NOT EXISTS campus;
CREATE DATABASE IF NOT EXISTS campus_staging;

GRANT ALL PRIVILEGES ON campus.* TO 'admin'@'$MYSQL_HOST_PATTERN';
GRANT ALL PRIVILEGES ON campus_staging.* TO 'admin'@'$MYSQL_HOST_PATTERN';

GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON campus.* TO 'app_rw'@'$MYSQL_HOST_PATTERN';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON campus_staging.* TO 'app_rw'@'$MYSQL_HOST_PATTERN';

GRANT SELECT ON campus.* TO 'app_ro'@'$MYSQL_HOST_PATTERN';
GRANT SELECT ON campus_staging.* TO 'app_ro'@'$MYSQL_HOST_PATTERN';

GRANT PROCESS, REPLICATION CLIENT ON *.* TO 'exporter'@'$MYSQL_HOST_PATTERN';
GRANT SELECT ON performance_schema.* TO 'exporter'@'$MYSQL_HOST_PATTERN';
SQL
}

mount_data_disk
install_mysql
configure_mysql
set_root_password
enforce_password_policy
create_users_and_grants
systemctl daemon-reload
systemctl enable --now campus-backup.timer
echo "db bootstrap finished"
