#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
ctx=kind-acs730
conf="$HOME/.kube/lab7-deployer.conf"
kubectl --context "$ctx" apply -f lab7/k8s/namespace.yaml
kubectl --context "$ctx" apply -f lab7/k8s/rbac.yaml
server=$(kubectl --context "$ctx" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
ca=$(kubectl --context "$ctx" config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
token=$(kubectl --context "$ctx" -n lab7 create token lab7-deployer --duration=24h)
[[ -n "$server" && -n "$ca" && -n "$token" ]]
tmp=$(mktemp "$HOME/.kube/lab7-deployer.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT
cat > "$tmp" <<CFG
apiVersion: v1
kind: Config
clusters:
- name: acs730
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
    cluster: acs730
    user: lab7-deployer
    namespace: lab7
current-context: deploy
CFG
unset token
mv -- "$tmp" "$conf"
check() {
  local expected=$1 answer
  shift
  answer=$(KUBECONFIG="$conf" kubectl auth can-i "$@") || [[ "$answer" == no ]]
  printf 'can %s: %s\n' "$*" "$answer"
  [[ "$answer" == "$expected" ]]
}
check yes patch deployments -n lab7
check no delete deployments -n lab7
check no get secrets -n lab7
check no create namespaces
check no delete nodes
