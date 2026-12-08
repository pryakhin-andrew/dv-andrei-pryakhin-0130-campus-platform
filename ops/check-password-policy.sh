#!/usr/bin/env bash
# CI gate: weak passwords must be rejected and strong ones accepted by /api/admin/check-password.
# Variant policy: min length 12, symbol required.
set -euo pipefail

usage() {
  echo "Usage: $0 <base-url>   e.g. $0 http://127.0.0.1:8000"
}

[[ $# -eq 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }

base=${1%/}
here=$(cd "$(dirname "$0")" && pwd)

weak=(
  "Sh0rt!pass"
  "NoSymbolsHere2026"
  "no-upper-case-42!"
  "NO-LOWER-CASE-42!"
  "No-Digits-Here-At-All!"
  "password123"
)
strong=(
  "Oscilloscope-Lab204!"
  "Centrifuge#Booking7"
  "$(python3 "$here/genpass.py")"
  "$(python3 "$here/genpass.py" 12)"
)

check() {
  local payload
  payload=$(python3 -c 'import json, sys; print(json.dumps({"password": sys.argv[1]}))' "$1")
  curl -fsS -m 5 -H 'content-type: application/json' -d "$payload" "$base/api/admin/check-password" \
    | python3 -c 'import json, sys; print(str(json.load(sys.stdin)["ok"]).lower())'
}

failed=0
for p in "${weak[@]}"; do
  if [[ "$(check "$p")" == "true" ]]; then
    echo "FAIL weak password accepted (length ${#p})"
    failed=1
  else
    echo "ok   weak password rejected (length ${#p})"
  fi
done
for p in "${strong[@]}"; do
  if [[ "$(check "$p")" == "true" ]]; then
    echo "ok   strong password accepted (length ${#p})"
  else
    echo "FAIL strong password rejected (length ${#p})"
    failed=1
  fi
done

exit "$failed"
