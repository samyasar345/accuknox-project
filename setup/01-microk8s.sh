#!/usr/bin/env bash
# Ubuntu 24.04: base packages + single-node MicroK8s cluster.
set -euo pipefail

sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget apt-transport-https ca-certificates gnupg lsb-release net-tools

sudo snap install microk8s --classic
sudo usermod -aG microk8s "$USER"
sudo microk8s status --wait-ready
sudo microk8s enable dns hostpath-storage

# Use plain kubectl/helm against MicroK8s
grep -q "alias kubectl=" ~/.bashrc || echo "alias kubectl='microk8s kubectl'" >> ~/.bashrc
grep -q "alias helm=" ~/.bashrc    || echo "alias helm='microk8s helm3'"     >> ~/.bashrc

sudo microk8s kubectl get nodes
echo "Log out and back in (or run 'newgrp microk8s') to use microk8s without sudo."
