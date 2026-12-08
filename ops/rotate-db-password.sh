#!/usr/bin/env bash
# Rotates the app_rw password with zero downtime:
#   1. new value in SSM
#   2. MySQL accepts old and new password (RETAIN CURRENT PASSWORD)
#   3. ESO re-syncs the Kubernetes Secret, pods restart with the new value
#   4. the old password is discarded
set -euo pipefail

usage() {
  echo "Usage: $0   (env: PREFIX, AWS_REGION; needs kubectl context of the cluster)"
}

[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }

prefix=${PREFIX:-dv-andrei-pryakhin-0130}
region=${AWS_REGION:-us-east-1}
here=$(cd "$(dirname "$0")" && pwd)
user=app_rw
namespaces=("$prefix-staging" "$prefix-prod")

db_instance=$(aws ec2 describe-instances --region "$region" \
  --filters "Name=tag:Name,Values=$prefix-mysql" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[[ "$db_instance" != "None" ]] || { echo "MySQL VM is not running" >&2; exit 1; }

run_on_db() {
  local command_id status
  command_id=$(aws ssm send-command --region "$region" --instance-ids "$db_instance" \
    --document-name AWS-RunShellScript --parameters "commands=[\"$1\"]" \
    --query Command.CommandId --output text)
  aws ssm wait command-executed --region "$region" --command-id "$command_id" --instance-id "$db_instance" || true
  status=$(aws ssm get-command-invocation --region "$region" --command-id "$command_id" \
    --instance-id "$db_instance" --query Status --output text)
  [[ "$status" == "Success" ]] || { echo "command on DB failed: $1 ($status)" >&2; exit 1; }
}

echo "1/4 new password -> SSM"
aws ssm put-parameter --region "$region" --name "/$prefix/db/$user" --type SecureString \
  --value "$(python3 "$here/genpass.py")" --overwrite >/dev/null

echo "2/4 MySQL keeps old and new password"
run_on_db "/usr/local/bin/sync-db-password.sh $user retain"

echo "3/4 re-sync secrets and restart pods"
for ns in "${namespaces[@]}"; do
  kubectl -n "$ns" annotate externalsecret "$prefix-campus-app" force-sync="$(date +%s)" --overwrite
done
sleep 15
for ns in "${namespaces[@]}"; do
  kubectl -n "$ns" rollout restart deployment "$prefix-campus-app"
  kubectl -n "$ns" rollout status deployment "$prefix-campus-app" --timeout=300s
done

echo "4/4 discard old password"
run_on_db "/usr/local/bin/sync-db-password.sh $user discard"
echo "rotation of $user finished"
