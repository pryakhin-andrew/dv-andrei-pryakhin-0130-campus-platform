variable "cluster_version" {
  description = "Kubernetes version of the EKS cluster"
  type        = string
}

variable "node_instance_type" {
  description = "Instance type of the EKS worker nodes"
  type        = string
}

variable "node_count" {
  description = "Number of EKS worker nodes, one per availability zone"
  type        = number
}

variable "db_instance_type" {
  description = "Instance type of the MySQL VM"
  type        = string
}

variable "db_data_disk_gb" {
  description = "Size of the separate EBS volume that holds /var/lib/mysql"
  type        = number
}

variable "password_min_length" {
  description = "Variant: minimum password length enforced by MySQL validate_password"
  type        = number
}

variable "password_require_symbol" {
  description = "Variant: whether a password must contain a symbol"
  type        = bool
}

variable "backup_cron_utc" {
  description = "Variant: daily backup schedule in cron format (minute hour * * *), UTC"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{1,2} [0-9]{1,2} \\* \\* \\*$", var.backup_cron_utc))
    error_message = "Only daily schedules like \"3 5 * * *\" are supported."
  }
}

variable "alert_error_rate_pct" {
  description = "Variant: 5xx error rate alert threshold in percent"
  type        = number
}

variable "alert_p95_ms" {
  description = "Variant: p95 latency alert threshold in milliseconds"
  type        = number
}
