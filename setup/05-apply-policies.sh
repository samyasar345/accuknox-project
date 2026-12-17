#!/usr/bin/env bash
# Deploy the test workload and the KubeArmor policies, then trigger both policies.
set -euo pipefail
cd "$(dirname "$0")/.."
k() { microk8s kubectl "$@"; }

k apply -f k8s/lab-ubuntu.yaml
k rollout status -n lab deploy/ubuntu --timeout=300s
k apply -f policies/

echo "--- Policy 1: read /etc/shadow (expect: Permission denied)"
k exec -n lab deploy/ubuntu -- cat /etc/shadow || true
echo "--- Policy 2: run curl (expect: Permission denied)"
k exec -n lab deploy/ubuntu -- curl -s google.com || true

echo "Check alerts: AccuKnox portal -> Runtime -> File / Process Violations"
