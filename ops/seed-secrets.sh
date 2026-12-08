#!/usr/bin/env bash
# Fills the SSM placeholders created by Terraform with generated values.
# Existing real values are kept unless --force is given.
set -euo pipefail

usage() {
  echo "Usage: $0 [--force]   (env: PREFIX, AWS_REGION)"
}

[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
force=false
[[ "${1:-}" == "--force" ]] && force=true

prefix=${PREFIX:-dv-andrei-pryakhin-0130}
region=${AWS_REGION:-us-east-1}
here=$(cd "$(dirname "$0")" && pwd)
placeholder="placeholder-set-by-ops-seed-secrets"

names=(db/root db/admin db/app_rw db/app_ro db/exporter app/secret_key grafana/admin_password)

for name in "${names[@]}"; do
  param="/$prefix/$name"
  current=$(aws ssm get-parameter --region "$region" --with-decryption --name "$param" \
    --query Parameter.Value --output text)

  if [[ "$current" != "$placeholder" && "$force" == false ]]; then
    echo "keep  $param"
    continue
  fi

  if [[ "$name" == "app/secret_key" ]]; then
    value=$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')
  else
    value=$(python3 "$here/genpass.py")
  fi

  aws ssm put-parameter --region "$region" --name "$param" --type SecureString \
    --value "$value" --overwrite >/dev/null
  echo "set   $param"
done
