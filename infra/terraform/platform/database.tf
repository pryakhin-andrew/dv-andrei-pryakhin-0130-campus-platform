locals {
  db_private_ip   = cidrhost(local.base.db_subnet_cidr, 10)
  db_host_pattern = "${join(".", slice(split(".", local.base.vpc_cidr), 0, 2))}.%"
  backup_time     = split(" ", var.backup_cron_utc)
  backup_calendar = format("*-*-* %02d:%02d:00 UTC", tonumber(local.backup_time[1]), tonumber(local.backup_time[0]))
}

data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

data "aws_subnet" "db" {
  id = local.base.db_subnet_id
}

resource "aws_security_group" "db" {
  name        = "${local.prefix}-db"
  description = "MySQL: reachable only from EKS nodes and pods"
  vpc_id      = local.base.vpc_id

  ingress {
    description     = "MySQL from EKS nodes and pods"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_eks_cluster.this.vpc_config[0].cluster_security_group_id]
  }

  egress {
    description = "HTTPS to package repos, SSM and S3 through the NAT gateway"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.prefix}-db" }
}

resource "aws_iam_role" "db" {
  name               = "${local.prefix}-db"
  assume_role_policy = data.aws_iam_policy_document.node_assume.json
}

resource "aws_iam_role_policy_attachment" "db_ssm_core" {
  role       = aws_iam_role.db.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "db" {
  statement {
    sid       = "ReadDbSecrets"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${local.base.region}:${data.aws_caller_identity.current.account_id}:parameter${local.base.ssm_prefix}/db/*"]
  }

  statement {
    sid       = "ListBackups"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${local.base.backups_bucket}"]
  }

  statement {
    sid       = "ReadWriteBackups"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["arn:aws:s3:::${local.base.backups_bucket}/mysql/*"]
  }
}

resource "aws_iam_role_policy" "db" {
  name   = "${local.prefix}-db"
  role   = aws_iam_role.db.id
  policy = data.aws_iam_policy_document.db.json
}

resource "aws_iam_instance_profile" "db" {
  name = "${local.prefix}-db"
  role = aws_iam_role.db.name
}

resource "aws_ebs_volume" "db_data" {
  availability_zone = data.aws_subnet.db.availability_zone
  size              = var.db_data_disk_gb
  type              = "gp3"
  encrypted         = true

  tags = { Name = "${local.prefix}-db-data" }
}

resource "aws_instance" "db" {
  ami                    = data.aws_ssm_parameter.al2023_arm64.value
  instance_type          = var.db_instance_type
  subnet_id              = local.base.db_subnet_id
  private_ip             = local.db_private_ip
  vpc_security_group_ids = [aws_security_group.db.id]
  iam_instance_profile   = aws_iam_instance_profile.db.name

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 10
    encrypted   = true
  }

  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/templates/db-cloud-init.sh.tftpl", {
    prefix                 = local.prefix
    region                 = local.base.region
    backup_bucket          = local.base.backups_bucket
    data_device            = "/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${replace(aws_ebs_volume.db_data.id, "-", "")}"
    host_pattern           = local.db_host_pattern
    password_min_length    = var.password_min_length
    password_special_chars = var.password_require_symbol ? 1 : 0
    backup_calendar        = local.backup_calendar
    lib_script             = file("${path.module}/../../../ops/db/lib.sh")
    bootstrap_script       = file("${path.module}/../../../ops/db/bootstrap.sh")
    sync_password_script   = file("${path.module}/../../../ops/db/sync-db-password.sh")
    backup_script          = file("${path.module}/../../../ops/backup.sh")
    restore_script         = file("${path.module}/../../../ops/restore.sh")
  })

  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = "${local.prefix}-mysql" }

  depends_on = [aws_route.private_default, aws_iam_role_policy.db]
}

resource "aws_volume_attachment" "db_data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.db_data.id
  instance_id = aws_instance.db.id
}
