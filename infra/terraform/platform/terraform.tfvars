cluster_version    = "1.36"
node_instance_type = "t3.large"
node_count         = 2

db_instance_type = "t4g.small"
db_data_disk_gb  = 10

password_min_length     = 12
password_require_symbol = true
backup_cron_utc         = "3 5 * * *"

alert_error_rate_pct = 4
alert_p95_ms         = 500
