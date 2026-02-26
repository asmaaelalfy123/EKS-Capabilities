# EKS Capabilities Demo

Provision an EKS cluster and use **EKS Capabilities** (ACK + KRO) to manage AWS resources and compose custom abstractions directly from Kubernetes.

![Architecture](eks-architecture.png)

## What This Does

1. **Terraform** provisions a VPC, EKS cluster, managed node group, and an IAM role for capabilities.
2. **ACK** (AWS Controllers for Kubernetes) creates DynamoDB tables and SQS queues via `kubectl`.
3. **KRO** (Kubernetes Resource Orchestrator) lets you define a `WebApp` custom resource that bundles a Deployment + Service + SQS Queue into a single manifest.
4. **RBAC** grants KRO permission to create its child resources.

## Project Structure

```
eks-control/
├── terraform/                    # Infrastructure as code
│   ├── vpc.tf                    # VPC with public/private subnets
│   ├── eks.tf                    # EKS cluster + node group
│   ├── capabilities-iam.tf       # IAM role for ACK/KRO
│   ├── variables.tf              # Cluster name, region, version
│   ├── outputs.tf                # Useful outputs (kubeconfig cmd, role ARN)
│   └── providers.tf              # AWS + Kubernetes providers
├── capabilities/
│   ├── 03-enable-capabilities.sh # Script to enable ACK + KRO on the cluster
│   ├── kro-webapp-resourcegroup.yaml  # WebApp CRD definition
│   └── kro-webapp-instance.yaml       # Sample WebApp instance
├── ack/
│   ├── dynamodb-table.yaml       # DynamoDB table (Eks-Dev-orders)
│   └── sqs-queue.yaml            # SQS queue (Eks-Dev-notifications)
├── argocd/                       # Optional Argo CD Application manifests
├── kro-rbac.yaml                 # ClusterRole + binding for KRO
├── eks-architecture.png
└── screenshots/                  # Result screenshots
```

## Prerequisites

- AWS CLI v2 with credentials configured
- Terraform >= 1.0
- kubectl

## Getting Started

### 1. Provision infrastructure

```bash
cd terraform
terraform init && terraform apply
```

Configure kubectl:

```bash
aws eks update-kubeconfig --region us-east-1 --name Eks-Capabilities
```

### 2. Enable ACK and KRO capabilities

```bash
cd capabilities
chmod +x 03-enable-capabilities.sh
./03-enable-capabilities.sh
```

Verify:

```bash
aws eks list-capabilities --cluster-name Eks-Capabilities --region us-east-1
```

### 3. Apply RBAC for KRO

```bash
kubectl apply -f kro-rbac.yaml
```

### 4. Create AWS resources with ACK

```bash
kubectl apply -f ack/dynamodb-table.yaml
kubectl apply -f ack/sqs-queue.yaml
```

ACK creates the resources in your AWS account:

![DynamoDB table created by ACK](screenshots/dynamodb-table-console.png)

![SQS queue created by ACK](screenshots/sqs-queue-console.png)

### 5. Deploy a WebApp with KRO

Define the custom resource type, then create an instance:

```bash
kubectl apply -f capabilities/kro-webapp-resourcegroup.yaml
kubectl apply -f capabilities/kro-webapp-instance.yaml
```

This single `WebApp` manifest creates a Deployment (2 replicas), a ClusterIP Service, and an SQS Queue.

Verify:

```bash
kubectl get webapp,deploy,svc,queue -n default
```

Access the app via port-forward:

```bash
kubectl port-forward svc/orders-app-svc 8080:80 -n default
```

![kubectl port-forward](screenshots/kubectl-port-forward.png)

![nginx welcome page at localhost:8080](screenshots/nginx-welcome-page.png)

## Cleanup

```bash
kubectl delete webapp orders-app -n default
kubectl delete -f ack/dynamodb-table.yaml
kubectl delete -f ack/sqs-queue.yaml
kubectl delete -f kro-rbac.yaml
aws eks delete-capability --cluster-name Eks-Capabilities --capability-name kro --region us-east-1
aws eks delete-capability --cluster-name Eks-Capabilities --capability-name ack --region us-east-1
cd terraform && terraform destroy
```
