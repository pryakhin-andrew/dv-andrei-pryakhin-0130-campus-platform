locals {
  secret_names = [
    "db/root",
    "db/admin",
    "db/app_rw",
    "db/app_ro",
    "db/exporter",
    "app/secret_key",
    "grafana/admin_password",
  ]
}

resource "aws_ssm_parameter" "secret" {
  for_each = toset(local.secret_names)

  name  = "/${var.prefix}/${each.value}"
  type  = "SecureString"
  value = "placeholder-set-by-ops-seed-secrets"

  lifecycle {
    ignore_changes = [value]
  }
}
