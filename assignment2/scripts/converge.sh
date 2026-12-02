#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../ansible"
: "${ASSIGNMENT2_SSM_BUCKET:?Set the SSM transfer bucket}"

for ((attempt = 1; attempt <= 30; attempt++)); do
  if ansible-inventory --list | jq -e '.assignment2_web.hosts | length == 2' >/dev/null &&
     ansible assignment2_web -m ansible.builtin.ping; then
    exec ansible-playbook site.yml --limit assignment2_web
  fi
  sleep 10
done

echo "Expected two tagged hosts reachable through Session Manager." >&2
exit 1
