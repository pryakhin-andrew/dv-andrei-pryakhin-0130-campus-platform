output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.this.name} --region ${local.base.region} --alias ${local.prefix}"
}

output "app_namespaces" {
  value = local.app_namespaces
}

output "db_instance_id" {
  value = aws_instance.db.id
}

output "db_private_ip" {
  value = aws_instance.db.private_ip
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}
