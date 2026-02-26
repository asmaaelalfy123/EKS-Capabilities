#!/bin/bash
# ============================================================
# Enable EKS Capabilities: ACK, KRO, and Argo CD
# Run these commands in order after the EKS cluster is ready
# ============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLUSTER_NAME="Eks-Capabilities"
REGION="us-east-1"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ROLE_NAME="Eks-Capabilities-capabilities-role"
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"

echo "Account: ${ACCOUNT_ID}"
echo "Role ARN: ${ROLE_ARN}"
echo ""

# =============================================================
# Step 1: Create IAM Role for EKS Capabilities
# =============================================================
echo "=== Step 1: Create IAM Role for EKS Capabilities ==="
aws iam create-role \
  --role-name "${ROLE_NAME}" \
  --assume-role-policy-document "file://${SCRIPT_DIR}/01-iam-trust-policy.json" \
  --tags Key=Environment,Value=dev Key=ManagedBy,Value=aws-cli 2>&1 || echo "Role already exists, skipping..."

# =============================================================
# Step 2: Grant PassRole permission to current user
# (Required: EKS needs to assume the capabilities role)
# =============================================================
echo ""
echo "=== Step 2: Grant iam:PassRole permission ==="
CALLER_ARN=$(aws sts get-caller-identity --query Arn --output text)
USER_NAME=$(echo "${CALLER_ARN}" | awk -F'/' '{print $NF}')

aws iam put-user-policy \
  --user-name "${USER_NAME}" \
  --policy-name "AllowPassRoleForEKSCapabilities" \
  --policy-document '{
    "Version": "2012-10-17",
    "Statement": [
      {
        "Effect": "Allow",
        "Action": "iam:PassRole",
        "Resource": "'"${ROLE_ARN}"'",
        "Condition": {
          "StringEquals": {
            "iam:PassedToService": "capabilities.eks.amazonaws.com"
          }
        }
      }
    ]
  }' 2>&1 || echo "PassRole policy already attached, skipping..."

echo "Waiting for IAM policy to propagate..."
sleep 10

# =============================================================
# Step 3: Attach ACK permissions (DynamoDB + SQS)
# =============================================================
echo ""
echo "=== Step 3: Attach ACK permissions (DynamoDB + SQS) ==="
aws iam put-role-policy \
  --role-name "${ROLE_NAME}" \
  --policy-name "Eks-Capabilities-ack-policy" \
  --policy-document "file://${SCRIPT_DIR}/02-ack-policy.json"

# =============================================================
# Step 4: Enable ACK Capability
# =============================================================
echo ""
echo "=== Step 4: Enable ACK Capability ==="
aws eks create-capability \
  --region "${REGION}" \
  --cluster-name "${CLUSTER_NAME}" \
  --capability-name "ack" \
  --type ACK \
  --role-arn "${ROLE_ARN}" \
  --delete-propagation-policy RETAIN 2>&1 || echo "ACK capability may already exist, skipping..."

echo "Waiting for ACK capability to become ACTIVE..."
aws eks wait capability-active \
  --cluster-name "${CLUSTER_NAME}" \
  --capability-name "ack" \
  --region "${REGION}" 2>/dev/null || sleep 60

# =============================================================
# Step 5: Enable KRO Capability
# =============================================================
echo ""
echo "=== Step 5: Enable KRO Capability ==="
aws eks create-capability \
  --region "${REGION}" \
  --cluster-name "${CLUSTER_NAME}" \
  --capability-name "kro" \
  --type KRO \
  --role-arn "${ROLE_ARN}" \
  --delete-propagation-policy RETAIN 2>&1 || echo "KRO capability may already exist, skipping..."

echo "Waiting for KRO capability to become ACTIVE..."
sleep 60

# =============================================================
# Step 6: Enable Argo CD Capability (requires IAM Identity Center)
# =============================================================
echo ""
echo "=== Step 6: Enable Argo CD Capability ==="
echo "NOTE: Argo CD requires AWS IAM Identity Center (SSO)."
echo ""
echo "If you have IAM Identity Center configured, run:"
echo ""
echo "  IDC_ARN=\$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text)"
echo ""
echo "  aws eks create-capability \\"
echo "    --region ${REGION} \\"
echo "    --cluster-name ${CLUSTER_NAME} \\"
echo "    --capability-name argocd \\"
echo "    --type ARGOCD \\"
echo "    --role-arn ${ROLE_ARN} \\"
echo "    --delete-propagation-policy RETAIN \\"
echo "    --configuration '{\"argoCd\":{\"awsIdc\":{\"idcInstanceArn\":\"\$IDC_ARN\",\"idcRegion\":\"${REGION}\"},\"rbacRoleMappings\":[{\"role\":\"ADMIN\",\"identities\":[{\"id\":\"<SSO_USER_ID>\",\"type\":\"SSO_USER\"}]}]}}'"

# =============================================================
# Done
# =============================================================
echo ""
echo "=== Done ==="
echo ""
echo "Verify capabilities:"
echo "  aws eks list-capabilities --cluster-name ${CLUSTER_NAME} --region ${REGION}"
echo ""
echo "Apply ACK resources:"
echo "  kubectl apply -f ${SCRIPT_DIR}/../ack/dynamodb-table.yaml"
echo "  kubectl apply -f ${SCRIPT_DIR}/../ack/sqs-queue.yaml"
echo ""
echo "Apply KRO resources:"
echo "  kubectl apply -f ${SCRIPT_DIR}/kro-webapp-resourcegroup.yaml"
echo "  kubectl apply -f ${SCRIPT_DIR}/kro-webapp-instance.yaml"