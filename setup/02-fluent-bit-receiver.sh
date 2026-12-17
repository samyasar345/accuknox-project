#!/usr/bin/env bash
# Ubuntu host: install Fluent Bit and run it as the receiver for Windows events.
set -euo pipefail
cd "$(dirname "$0")/.."

curl -fsSL https://packages.fluentbit.io/fluentbit.key \
  | sudo gpg --dearmor -o /usr/share/keyrings/fluentbit-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/fluentbit-archive-keyring.gpg] https://packages.fluentbit.io/ubuntu/noble noble main" \
  | sudo tee /etc/apt/sources.list.d/fluentbit.list
sudo apt update && sudo apt install -y fluent-bit

sudo cp fluent-bit/ubuntu/fluent-bit.conf /etc/fluent-bit/fluent-bit.conf
sudo systemctl enable --now fluent-bit
sudo systemctl restart fluent-bit

sudo ss -tulnp | grep 24224 && echo "Receiver listening on 24224"
