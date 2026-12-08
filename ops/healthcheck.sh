#!/usr/bin/env bash
# Checks liveness and readiness of the app. Exit code 0 only if both pass.
set -euo pipefail

usage() {
  echo "Usage: $0 <base-url>   e.g. $0 http://dv-andrei-pryakhin-0130-alb-123.us-east-1.elb.amazonaws.com"
}

[[ $# -eq 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }

base=${1%/}
status=0

for path in /healthz /readyz; do
  if body=$(curl -fsS -m 5 "$base$path"); then
    echo "OK   $path $body"
  else
    echo "FAIL $path" >&2
    status=1
  fi
done

exit "$status"
