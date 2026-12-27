#!/usr/bin/env bash
set -euo pipefail

samples=${1:-12}
interval=${2:-10}
for ((index=0; index<samples; index++)); do
  timestamp=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
  mapfile -t containers < <(docker ps -q --filter label=com.docker.compose.project=cc-dasradio)
  if (( ${#containers[@]} )); then
    docker stats --no-stream \
      --format "{\"timestamp\":\"$timestamp\",\"container\":{{json .Name}},\"cpu\":{{json .CPUPerc}},\"memory\":{{json .MemUsage}}}" \
      "${containers[@]}"
  fi
  if (( index+1<samples )); then sleep "$interval"; fi
done
