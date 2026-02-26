output "cluster_endpoint" {
  description = "Endpoint for EKS control plane"
  value       = module.eks.cluster_endpoint
}

output "cluster_name" {
  description = "Kubernetes Cluster Name"
  value       = module.eks.cluster_name
}

output "cluster_security_group_id" {
  description = "Security group ID attached to the cluster control plane"
  value       = module.eks.cluster_security_group_id
}

output "region" {
  description = "AWS region"
  value       = var.region
}

output "configure_kubectl" {
  description = "Configure kubectl command"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "oidc_provider_arn" {
  description = "ARN of the OIDC Provider for EKS"
  value       = module.eks.oidc_provider_arn
}

output "capabilities_role_arn" {
  description = "IAM Role ARN for EKS Capabilities (ACK, KRO, Argo CD)"
  value       = aws_iam_role.eks_capabilities.arn
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnets" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

output "enable_ack" {
  description = "Command to enable ACK capability"
  value       = "aws eks create-capability --region ${var.region} --cluster-name ${module.eks.cluster_name} --capability-name ack --type ACK --role-arn ${aws_iam_role.eks_capabilities.arn} --delete-propagation-policy RETAIN"
}

output "enable_kro" {
  description = "Command to enable KRO capability"
  value       = "aws eks create-capability --region ${var.region} --cluster-name ${module.eks.cluster_name} --capability-name kro --type KRO --role-arn ${aws_iam_role.eks_capabilities.arn} --delete-propagation-policy RETAIN"
}