#!/usr/bin/env bash
# Run on the server (Oracle A1 / Ubuntu 24.04). Usage: ./install-k3s.sh <PUBLIC_IP>
set -euo pipefail
PUBLIC_IP="${1:?usage: install-k3s.sh <PUBLIC_IP>}"

# Download and verify the official k3s install script before executing.
INSTALL_SCRIPT="$(mktemp)"
curl -sfL https://get.k3s.io -o "${INSTALL_SCRIPT}"
# NOTE: pin the expected sha256 of https://get.k3s.io here and uncomment the
# verification block below once you have the current hash (it changes per release).
# EXPECTED_SHA256="<paste current hash>"
# ACTUAL_SHA256="$(sha256sum "${INSTALL_SCRIPT}" | awk '{print $1}')"
# [ "${ACTUAL_SHA256}" = "${EXPECTED_SHA256}" ] || { echo "checksum mismatch"; exit 1; }

INSTALL_K3S_EXEC="server --tls-san ${PUBLIC_IP} --write-kubeconfig-mode 644" sh "${INSTALL_SCRIPT}"
rm -f "${INSTALL_SCRIPT}"
sudo k3s kubectl get nodes

# Kubeconfig for GitHub Actions (base64) -> store as repo secret KUBECONFIG_B64
sed "s/127.0.0.1/${PUBLIC_IP}/" /etc/rancher/k3s/k3s.yaml | base64 -w0 > "$HOME/kubeconfig.b64"
echo "Wrote ~/kubeconfig.b64. Open TCP 6443 (and 80/443) in the OCI security list and the host firewall."
