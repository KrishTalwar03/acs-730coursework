#!/usr/bin/env bash
# Run only on the live workstation. Never replace real evidence with fixtures.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
out="$root/evidence"
mkdir -p "$out"
k=(kubectl --context kind-acs730-lab7 -n lab7)
capture() {
  local file=$1 tmp
  shift
  tmp=$(mktemp "$out/.capture.XXXXXX")
  local rc
  set +e
  (set -e; "$@") >"$tmp" 2>&1
  rc=$?
  set -e
  if (( rc == 0 )); then
    cat "$tmp"
    mv -- "$tmp" "$out/$file"
  else
    cat "$tmp" >&2
    rm -f -- "$tmp"
    return 1
  fi
}
versions() {
  kind version
  kubectl version --client
  "${k[@]}" wait --for=condition=Ready node --all --timeout=120s
  "${k[@]}" get nodes -o wide
}
service() {
  "${k[@]}" rollout status deployment/lab4-app --timeout=120s
  [[ "$("${k[@]}" get deployment lab4-app -o jsonpath='{.status.readyReplicas}')" == 2 ]]
  "${k[@]}" get deployment,pods,service
  printf '\nGET http://127.0.0.1:8080/healthz\n'
  curl -fsS --max-time 5 http://127.0.0.1:8080/healthz
}
scale_and_heal() {
  local pod
  echo "Before scaling"
  "${k[@]}" get pods -l app.kubernetes.io/name=lab4-app
  "${k[@]}" scale deployment/lab4-app --replicas=3
  "${k[@]}" rollout status deployment/lab4-app --timeout=120s
  [[ "$("${k[@]}" get deployment lab4-app -o jsonpath='{.status.readyReplicas}')" == 3 ]]
  echo "After scaling to three"
  "${k[@]}" get pods -l app.kubernetes.io/name=lab4-app
  pod=$("${k[@]}" get pods -l app.kubernetes.io/name=lab4-app -o jsonpath='{.items[0].metadata.name}')
  "${k[@]}" delete pod "$pod"
  "${k[@]}" rollout status deployment/lab4-app --timeout=120s
  echo "After deletion and replacement"
  "${k[@]}" get pods -l app.kubernetes.io/name=lab4-app
  "${k[@]}" scale deployment/lab4-app --replicas=2
  "${k[@]}" rollout status deployment/lab4-app --timeout=120s
}
scoped_access() {
  local os_user=$1 expected answer rc
  shift
  while (( $# )); do
    expected=$1
    printf '\n$ kubectl -n %s auth can-i %s %s\n' "$2" "$3" "$4"
    rc=0
    answer=$(sudo -u "$os_user" env KUBECONFIG=/etc/lab7/deployer.kubeconfig kubectl -n "$2" auth can-i "$3" "$4") || rc=$?
    printf '%s\n' "$answer"
    [[ "$answer" == "$expected" && ( "$rc" == 0 || "$rc" == 1 ) ]] || return 1
    shift 4
  done
}
undo() {
  "${k[@]}" rollout history deployment/lab4-app
  "${k[@]}" rollout undo deployment/lab4-app
  "${k[@]}" rollout status deployment/lab4-app --timeout=120s
  "${k[@]}" get deployment,pods
  curl -fsS --max-time 5 http://127.0.0.1:8080/healthz
}
case "${1:-}" in
  week9)
    capture week09-node-ready.txt versions
    capture week09-deployment-and-nodeport.txt service
    capture week09-scale-and-heal.txt scale_and_heal
    ;;
  auth)
    capture week10-auth-can-i.txt scoped_access "${2:?Pass the runner Linux user}" \
      yes lab7 patch deployments.apps/lab4-app \
      yes lab7 watch deployments.apps/lab4-app \
      no lab7 patch deployments.apps/other-app \
      no lab7 get secrets \
      no default patch deployments.apps/lab4-app
    ;;
  undo)
    capture week10-rollout-undo.txt undo
    ;;
  *)
    echo "Usage: $0 {week9|auth <runner-linux-user>|undo}" >&2
    exit 2
    ;;
esac
