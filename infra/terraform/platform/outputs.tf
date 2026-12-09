output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.this.name
}

output "kubeconfig_command" {
  description = "Command that writes the kubeconfig for this cluster"
  value       = "aws eks update-kubeconfig --name ${aws_eks_cluster.this.name} --region ${local.base.region} --alias ${local.prefix}"
}

output "app_namespaces" {
  description = "Kubernetes namespaces of the app, staging and prod"
  value       = local.app_namespaces
}

output "db_instance_id" {
  description = "Instance ID of the MySQL VM, used for SSM sessions"
  value       = aws_instance.db.id
}

output "db_private_ip" {
  description = "Private IP of the MySQL VM"
  value       = aws_instance.db.private_ip
}

output "nat_public_ip" {
  description = "Public IP of the NAT gateway, the source address of all outbound traffic"
  value       = aws_eip.nat.public_ip
}
