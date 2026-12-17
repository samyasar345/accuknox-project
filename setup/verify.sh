#!/usr/bin/env bash
# End-to-end checks for the Windows -> Ubuntu -> cluster log pipeline and the agents.
set -uo pipefail
k() { microk8s kubectl "$@"; }

echo "== Nodes";                  k get nodes
echo "== KubeArmor";              k get pods -n kubearmor
echo "== AccuKnox agents";        k get pods -n agents
echo "== Host receiver on 24224"; sudo ss -tulnp | grep 24224
echo "== Latest forwarded Windows events (look for EventID 4624/4625/4688)"
k logs -n agents -l app=fb-receiver --tail=20
