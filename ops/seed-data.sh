#!/usr/bin/env bash
# Creates demo lab equipment bookings through the public API.
set -euo pipefail

usage() {
  echo "Usage: $0 <base-url>"
}

[[ $# -eq 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }

base=${1%/}
bookings=(
  "Oscilloscope Rigol DS1054Z|Lab 204, 2026-12-10 10:00-12:00, electronics group"
  "Centrifuge Eppendorf 5424|Lab 112, 2026-12-10 14:00-15:00, biology practicum"
  "3D printer Prusa MK4|Makerspace, 2026-12-11 09:00-13:00, robotics club"
  "Spectrophotometer UV-1900|Lab 305, 2026-12-11 11:00-12:30, chemistry thesis"
  "Soldering station Hakko FX-888D|Lab 204, 2026-12-12 15:00-17:00, IoT course"
)

for booking in "${bookings[@]}"; do
  payload=$(python3 -c 'import json, sys; t, d = sys.argv[1].split("|"); print(json.dumps({"title": t, "description": d}))' "$booking")
  curl -fsS -m 5 -H 'content-type: application/json' -d "$payload" "$base/api/items" >/dev/null
  echo "booked: ${booking%%|*}"
done
