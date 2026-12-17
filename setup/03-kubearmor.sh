#!/usr/bin/env bash
# Install KubeArmor (runtime enforcement via Linux Security Modules).
set -euo pipefail

microk8s helm3 repo add kubearmor https://kubearmor.github.io/charts
microk8s helm3 repo update
microk8s helm3 upgrade --install kubearmor kubearmor/kubearmor \
  --namespace kubearmor --create-namespace

microk8s kubectl get pods -n kubearmor
