#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
name=acs730-lab7
context=kind-$name
kind version
kubectl version --client
if ! kind get clusters | grep -Fxq "$name"; then
  kind create cluster --name "$name" --config "$root/lab7/kind-cluster.yaml" --wait 180s
fi
docker build -t acs730-lab4:lab7 "$root/lab4"
kind load docker-image --name "$name" acs730-lab4:lab7
kubectl --context "$context" apply -f "$root/lab7/k8s/namespace.yaml"
for object in configmap secret service rbac; do
  kubectl --context "$context" apply -f "$root/lab7/k8s/$object.yaml"
done
# Re-running setup should not reset an image already deployed by CI.
if ! kubectl --context "$context" -n lab7 get deployment lab4-app -o name --ignore-not-found | grep -q .; then
  kubectl --context "$context" apply -f "$root/lab7/k8s/deployment.yaml"
fi
kubectl --context "$context" -n lab7 rollout status deployment/lab4-app --timeout=120s
