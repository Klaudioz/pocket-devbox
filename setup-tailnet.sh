#!/usr/bin/env bash
# Run from the admin account. Joins the host to your tailnet and publishes
# loopback T3 and Kanvas over HTTPS, which Safari on a phone accepts without warnings.
set -euo pipefail
[[ "$(uname -s)" == Linux && "$EUID" != 0 ]] || { echo "Run as the admin account, not root." >&2; exit 1; }
[[ $# == 1 && "$1" =~ ^[a-z0-9-]+$ ]] || { echo "Usage: $0 HOSTNAME" >&2; exit 2; }
if ! command -v tailscale >/dev/null; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL https://tailscale.com/install.sh -o "$tmp/install.sh"
  sudo sh "$tmp/install.sh"
fi
sudo systemctl enable --now tailscaled
state() { tailscale status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["BackendState"])'; }
if [[ "$(state)" != Running ]]; then
  echo "Open the sign-in link below with the tailnet owner's account."
  sudo tailscale up --hostname "$1"
fi
sudo tailscale serve --bg --https=443 http://127.0.0.1:3773 >/dev/null
sudo tailscale serve --bg --https=8443 http://127.0.0.1:8765 >/dev/null
tailscale serve status
tailscale status --json | python3 -c 'import json,sys; h = "https://" + json.load(sys.stdin)["Self"]["DNSName"].rstrip("."); print(f"T3 Code: {h}\nKanvas:  {h}:8443/")'
