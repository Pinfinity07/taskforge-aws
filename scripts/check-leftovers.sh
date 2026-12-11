#!/usr/bin/env bash
# List anything from this project still in the account. Asks AWS directly instead of
# trusting Terraform's state, which only knows about things Terraform created.
source "$(dirname "$0")/common.sh"
say "Looking for leftovers in $AWS_REGION"
FOUND=0
check() { # name, command...
  local name="$1" out; shift
  out="$("$@" --output text 2>&1 | grep -v '^None$' || true)"
  if [ -n "$out" ]; then FOUND=1; printf 'LEFT   %-24s %s\n' "$name" "$(tr '\n\t' '  ' <<<"$out")"; else printf 'clean  %s\n' "$name"; fi
}
VPCS='Vpcs[?!IsDefault].VpcId'
check "Terraform state"         bash -c "terraform -chdir='$ROOT/infra' state list | grep -v '^data\.' #"
check "RDS instances"           aws rds describe-db-instances --query 'DBInstances[].DBInstanceIdentifier'
check "RDS snapshots"           aws rds describe-db-snapshots --snapshot-type manual --query 'DBSnapshots[].DBSnapshotIdentifier'
check "RDS automated backups"   aws rds describe-db-instance-automated-backups --query 'DBInstanceAutomatedBackups[].DBInstanceIdentifier'
check "Load balancers"          aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'
check "API Gateways"            aws apigatewayv2 get-apis --query 'Items[].Name'
check "VPC links"               aws apigatewayv2 get-vpc-links --query 'Items[].Name'
check "ECS clusters"            aws ecs list-clusters --query 'clusterArns'
check "ECR repositories"        aws ecr describe-repositories --query 'repositories[].repositoryName'
check "CloudFront"              aws cloudfront list-distributions --query 'DistributionList.Items[].Id'
check "Secrets Manager"         aws secretsmanager list-secrets --include-planned-deletion --query 'SecretList[].Name'
check "SSM parameters"          aws ssm describe-parameters --query 'Parameters[].Name'
check "Log groups"              aws logs describe-log-groups --query 'logGroups[].logGroupName'
check "CloudWatch alarms"       aws cloudwatch describe-alarms --query 'MetricAlarms[].AlarmName'
check "NAT gateways"            aws ec2 describe-nat-gateways --filter Name=state,Values=available,pending --query 'NatGateways[].NatGatewayId'
check "Elastic IPs"             aws ec2 describe-addresses --query 'Addresses[].PublicIp'
check "Network interfaces"      aws ec2 describe-network-interfaces --query 'NetworkInterfaces[].NetworkInterfaceId'
check "EC2 instances"           aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId'
check "EBS volumes"             aws ec2 describe-volumes --query 'Volumes[].VolumeId'
check "VPCs (non-default)"      aws ec2 describe-vpcs --query "$VPCS"
echo; [ $FOUND = 0 ] && echo "Nothing left." || { echo "Something is still there, see LEFT above." >&2; exit 1; }
