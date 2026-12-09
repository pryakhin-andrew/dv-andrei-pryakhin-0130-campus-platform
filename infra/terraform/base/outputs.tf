output "prefix" {
  description = "Resource name prefix from the variant"
  value       = var.prefix
}

output "region" {
  description = "AWS region of the whole project"
  value       = var.region
}

output "vpc_id" {
  description = "ID of the project VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC, the variant vpc_cidr"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnets for the ALB and the NAT gateway"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnets for the EKS nodes and pods"
  value       = aws_subnet.private[*].id
}

output "db_subnet_id" {
  description = "Private subnet of the MySQL VM"
  value       = aws_subnet.db.id
}

output "db_subnet_cidr" {
  description = "CIDR of the MySQL subnet"
  value       = aws_subnet.db.cidr_block
}

output "private_route_table_id" {
  description = "Route table of the private subnets, the platform stack adds the NAT route to it"
  value       = aws_route_table.private.id
}

output "ecr_repository_url" {
  description = "ECR repository for the campus-app image"
  value       = aws_ecr_repository.app.repository_url
}

output "ecr_repository_arn" {
  description = "ARN of the ECR repository"
  value       = aws_ecr_repository.app.arn
}

output "backups_bucket" {
  description = "S3 bucket for MySQL backups with the 30 day lifecycle"
  value       = aws_s3_bucket.this["backups"].id
}

output "uploads_bucket" {
  description = "S3 bucket for app attachments"
  value       = aws_s3_bucket.this["uploads"].id
}

output "github_role_arn" {
  description = "IAM role that GitHub Actions assumes through OIDC"
  value       = aws_iam_role.github.arn
}

output "ssm_prefix" {
  description = "SSM Parameter Store path that holds all project secrets"
  value       = "/${var.prefix}"
}
