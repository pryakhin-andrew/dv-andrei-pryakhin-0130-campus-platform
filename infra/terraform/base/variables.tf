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

variable "github_oidc_sub_prefix" {
  description = "Immutable OIDC subject prefix of the repository allowed to assume the CI role: repo:<owner>@<owner_id>/<name>@<repo_id>"
  type        = string
}
