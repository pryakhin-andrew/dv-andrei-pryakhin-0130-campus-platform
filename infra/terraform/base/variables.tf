variable "prefix" {
  description = "Resource name prefix from the personal variant"
  type        = string
}

variable "region" {
  description = "AWS region for every resource"
  type        = string
}

variable "azs" {
  description = "Two availability zones used by the platform"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR from the personal variant"
  type        = string
}

variable "backup_retention_days" {
  description = "How long MySQL backups are kept in S3"
  type        = number
}

variable "github_repo" {
  description = "owner/name of the GitHub repository allowed to assume the CI role"
  type        = string
}
