#!/usr/bin/env bash
# Run on the Linux host after setup.sh, agent authentication and T3 project setup.
set -euo pipefail
[[ "$(uname -s)" == Linux && "$EUID" != 0 ]] || { echo "Use the Linux development account." >&2; exit 1; }
export PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:/usr/local/bin:/usr/bin:/bin"
export REX_AUTOSTART=0 TR3X_REX=/usr/local/bin/rex
unset REX_SERVER REX_CONFIG REX_BLOCK REX_CLIENT
case "$(uname -m)" in
  x86_64) arch=x86_64; digest=7c11b47f9074cd14b64f5c3c2359182e7d32fbd3df94c150b960057cf1f12a37 ;;
  aarch64) arch=aarch64; digest=c241ec6a794ab460b9465077dc7450581c375c20a3e0baa687fcd83b1b819b87 ;;
  *) echo "Unsupported Linux architecture." >&2; exit 1 ;;
esac
systemctl --user is-active --quiet pocket-devbox.service
"$TR3X_REX" --autostart=false ls >/dev/null
t3 service status
config="${XDG_CONFIG_HOME:-$HOME/.config}/rex"
if [[ -L "$config/init.lua" || -L "$config/tr3x.lua" ]]; then
  echo "Refusing to modify a symlinked Rex config." >&2
  exit 1
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl --fail --silent --show-error --location \
  "https://github.com/macnason/tr3x/releases/download/v0.3.0/tr3x-linux-$arch.tar.gz" \
  -o "$tmp/release.tar.gz"
echo "$digest  $tmp/release.tar.gz" | sha256sum --check -
tar -xzf "$tmp/release.tar.gz" -C "$tmp" "tr3x-linux-$arch/tr3x"
binary="$tmp/tr3x-linux-$arch/tr3x"
# Avoid upstream install.sh, which creates a competing rex-server.service.
"$binary" updates off
"$binary" install </dev/null
"$HOME/.local/bin/tr3x" doctor
