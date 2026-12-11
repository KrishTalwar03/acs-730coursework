#!/usr/bin/env bash
set -euo pipefail
umask 077
use_context=kind-acs730-lab7
runner_user="${1:?Usage: create-deployer-config.sh <non-root-runner-linux-user>}"
uid="$(id -u "$runner_user")"
[[ "$uid" != 0 ]] || { echo "Use a non-root runner account." >&2; exit 1; }
tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT
server="$(kubectl --context "$use_context" config view --minify -o jsonpath='{.clusters[0].cluster.server}')"
ca="$(kubectl --context "$use_context" config view --raw --flatten --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')"
[[ "$server" == https://127.0.0.1:* && -n "$ca" ]]
token="$(kubectl --context "$use_context" -n lab7 create token lab7-deployer --duration=4h)"
[[ -n "$token" ]]
cat >"$tmp" <<EOF
apiVersion: v1
kind: Config
clusters:
  - name: lab7
    cluster:
      server: $server
      certificate-authority-data: $ca
users:
  - name: lab7-deployer
    user:
      token: $token
contexts:
  - name: deploy
    context:
      cluster: lab7
      user: lab7-deployer
      namespace: lab7
current-context: deploy
EOF
unset token
sudo install -d -m 0755 /etc/lab7
sudo install -o "$runner_user" -m 0600 "$tmp" /etc/lab7/deployer.kubeconfig
