#!/usr/bin/env bash
# Onboard the cluster to AccuKnox. Register the cluster in the portal first
# (Settings -> Manage cluster -> Onboard); it generates the join token and tenant ID.
#
#   ACCUKNOX_JOIN_TOKEN=... ACCUKNOX_TENANT_ID=... ./setup/04-accuknox-agents.sh
#
# Never commit the join token. It authorizes agents to connect to your tenant.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${ACCUKNOX_JOIN_TOKEN:?set ACCUKNOX_JOIN_TOKEN}"
: "${ACCUKNOX_TENANT_ID:?set ACCUKNOX_TENANT_ID}"
CLUSTER_NAME="${CLUSTER_NAME:-test5}"
ACCUKNOX_URL="${ACCUKNOX_URL:-demo.accuknox.com}"   # app.accuknox.com for production tenants

microk8s helm3 upgrade --install agents oci://public.ecr.aws/k9v9d5v2/kspm-runtime \
  -n agents --create-namespace \
  --set global.agents.enabled=true \
  --set global.agents.joinToken="$ACCUKNOX_JOIN_TOKEN" \
  --set global.agents.url="$ACCUKNOX_URL" \
  --set kubearmor-operator.enabled=true \
  --set kubearmor-operator.autoDeploy=true \
  --set global.enableJobsUrl=true \
  --set global.kiem.enabled=true \
  --set global.riskassessment.enabled=true \
  --set global.cis.enabled=true \
  --set global.tenantId="$ACCUKNOX_TENANT_ID" \
  --set global.clusterName="$CLUSTER_NAME" \
  --set global.cronTab="17 03 * * *" \
  --version v0.1.12

# In-cluster receiver for forwarded Windows events
microk8s kubectl apply -f k8s/fb-receiver.yaml
microk8s kubectl get pods -n agents
