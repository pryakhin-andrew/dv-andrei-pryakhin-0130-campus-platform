output "prefix" {
  value = var.prefix
}

output "region" {
  value = var.region
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "db_subnet_id" {
  value = aws_subnet.db.id
}

output "db_subnet_cidr" {
  value = aws_subnet.db.cidr_block
}

output "private_route_table_id" {
  value = aws_route_table.private.id
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "ecr_repository_arn" {
  value = aws_ecr_repository.app.arn
}

output "backups_bucket" {
  value = aws_s3_bucket.this["backups"].id
}

output "uploads_bucket" {
  value = aws_s3_bucket.this["uploads"].id
}

output "github_role_arn" {
  value = aws_iam_role.github.arn
}

output "ssm_prefix" {
  value = "/${var.prefix}"
}
