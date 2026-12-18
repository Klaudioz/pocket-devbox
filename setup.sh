#!/usr/bin/env bash
set -euo pipefail

# Provision a fresh Linux account. Do not interrupt running sessions on updates.
[[ "$(uname -s)" == Linux && "$EUID" != 0 ]] || { echo "Use a regular Linux account." >&2; exit 1; }
cd "$(dirname "$0")"
[[ "$PWD" -ef "$HOME/pocket-devbox" ]] || { echo "Clone to ~/pocket-devbox." >&2; exit 1; }
export PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:/usr/local/bin:/usr/bin:/bin"
for tool in git gh python3 node loginctl systemctl; do
  command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
[[ -x /usr/local/bin/rex ]] || { echo "Install Rex at /usr/local/bin/rex." >&2; exit 1; }
node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 20 ? 1 : 0)' || {
  echo "Node.js 20 or newer required." >&2
  exit 1
}
for unit in rex.socket rex.service rex-server.service; do
  if systemctl --user is-enabled --quiet "$unit" || systemctl --user is-active --quiet "$unit"; then
    echo "Existing $unit detected. Resolve the competing Rex service first." >&2
    exit 1
  fi
done
ext="$HOME/.local/share/rex/engineering/rex-extensions"
pin=1b96a4df6f09261d2785d77cc6c26e463e4a6ba9
if [[ ! -e "$ext" ]]; then
  git clone --no-checkout https://github.com/luongnv89/rex-extensions.git "$ext"
  git -C "$ext" checkout --detach "$pin"
fi
if [[ "$(git -C "$ext" rev-parse HEAD)" != "$pin" || -n "$(git -C "$ext" status --porcelain)" ]]; then
  echo "Expected clean pinned extensions at $ext" >&2
  exit 1
fi
/usr/local/bin/rex config check "$PWD/rex/init.lua"
# Accounts reached through sudo cannot authorize linger themselves: run
# `sudo loginctl enable-linger USER` from an admin account first.
if [[ "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null)" != yes ]]; then
  loginctl enable-linger
fi
[[ "$(loginctl show-user "$USER" -p Linger --value)" == yes ]]
units="$HOME/.config/systemd/user"
mkdir -p "$units"
install -m 644 systemd/pocket-{devbox,tabs}.service "$units/"
systemctl --user daemon-reload
systemctl --user enable --now pocket-devbox.service
systemctl --user is-active pocket-devbox.service
echo "Check rex --autostart=false server status for Tailscale enrollment."
echo "On upgrades, restart pocket-devbox.service after saving work to apply changes."
