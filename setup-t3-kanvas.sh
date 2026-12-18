#!/usr/bin/env bash
# Run as the development user after setup.sh and setup-tailnet.sh. Starts headless T3,
# installs t3-kanvas in ~/t3-kanvas and opens Kanvas and T3 to the tailnet only.
# Safe to repeat: it never replaces a changed t3-kanvas unit or a running service.
# Pass --poll to also enable automatic dispatch, after manual runs work.
set -euo pipefail
[[ "$(uname -s)" == Linux && "$EUID" != 0 ]] || { echo "Use the Linux development account." >&2; exit 1; }
cd "$(dirname "$0")"
[[ "$PWD" -ef "$HOME/pocket-devbox" ]] || { echo "Clone to ~/pocket-devbox." >&2; exit 1; }
case "${1:-}" in --poll) poll=1 ;; "") poll= ;; *) echo "Usage: $0 [--poll]" >&2; exit 2 ;; esac
export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
for tool in git python3 curl tailscale; do
  command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
[[ -x "$HOME/.local/bin/t3" ]] || { echo "Install the T3 CLI in ~/.local/bin first." >&2; exit 1; }
host="$(tailscale status --json | python3 -c '
import json, sys
d = json.load(sys.stdin)
if d["BackendState"] != "Running": sys.exit("Tailscale is not running. Run setup-tailnet.sh from the admin account.")
print(d["Self"]["DNSName"].rstrip("."))')"
t3_url="https://$host"
units="$HOME/.config/systemd/user"
mkdir -p "$units"
wait_http() { for _ in $(seq 60); do curl -fs -o /dev/null "$1" && return; sleep 1; done; echo "No answer from $1" >&2; exit 1; }

# 1. Headless T3 on loopback. This repository owns its unit.
install -m 644 systemd/t3-kanvas-server.service "$units/"
systemctl --user daemon-reload
systemctl --user enable --now t3-kanvas-server.service
wait_http http://127.0.0.1:3773/

# 2. The controller: a clean clone of main, which its upgrader keeps current.
app="$HOME/t3-kanvas"
if [[ ! -e "$app" ]]; then
  git clone https://github.com/Klaudioz/t3-kanvas.git "$app"
fi
[[ -z "$(git -C "$app" status --porcelain)" ]] || { echo "$app has local changes. Resolve them first." >&2; exit 1; }
if [[ ! -x "$app/.venv/bin/python" ]]; then
  python3 -m venv "$app/.venv"
  "$app/.venv/bin/python" -m pip install --quiet -r "$app/requirements.txt"
  (cd "$app" && .venv/bin/python -m unittest -q)
fi
if [[ ! -f "$app/config.toml" ]]; then
  cp "$app/example.toml" "$app/config.toml"
  echo "Edit $app/config.toml for your project and board, then run this again." >&2
  exit 1
fi

# 3. Point every controller configuration's T3 links at the tailnet address.
changed=
for config in "$app/config.toml" "$HOME"/.config/t3-kanvas/*/config.toml; do
  [[ -f "$config" ]] || continue
  status=0
  python3 - "$config" "$t3_url" <<'PY' || status=$?
import re, sys, tomllib
from pathlib import Path
path, url = Path(sys.argv[1]), sys.argv[2]
text = path.read_text()
if tomllib.loads(text).get("t3_url") == url:
    sys.exit(3)
line = f't3_url = "{url}"'
new, n = re.subn(r'(?m)^t3_url\s*=.*$', line, text, count=1)
if not n:
    new = text.rstrip("\n") + "\n" + line + "\n" if "\n[" not in text else line + "\n" + text
assert tomllib.loads(new)["t3_url"] == url
path.write_text(new)
PY
  case "$status" in
    0) echo "Set t3_url in $config"; changed=1 ;;
    3) ;;
    *) echo "Could not update t3_url in $config" >&2; exit 1 ;;
  esac
done

# 4. t3-kanvas's units. Keep any copy edited on this host, such as a board service
# that serves more projects, and say so.
for file in "$app"/systemd/*.service "$app"/systemd/*.timer; do
  name="$(basename "$file")"
  if [[ ! -e "$units/$name" ]]; then
    install -m 644 "$file" "$units/"
  elif ! cmp -s "$file" "$units/$name"; then
    echo "Keeping this host's $name, which differs from $file."
  fi
done
systemctl --user daemon-reload
systemctl --user enable --now t3-kanvas-board.service t3-kanvas-upgrade.timer
if [[ -n "$changed" ]]; then
  systemctl --user restart t3-kanvas-board.service
fi
[[ -n "$poll" ]] && systemctl --user enable --now t3-kanvas.timer

# 5. Kanvas's own Tailscale listener. It remembers the setting across restarts.
wait_http http://127.0.0.1:8765/api/boards
board="$(curl -fs http://127.0.0.1:8765/api/boards | python3 -c '
import json, sys
boards = json.load(sys.stdin)["boards"]
print(boards[0]["name"] if boards else "")')"
if [[ -z "$board" ]]; then
  echo "No Kanvas board is open. Create the board in config.toml with kanvas init, then run this again." >&2
  exit 1
fi
curl -fs -X POST -H 'Content-Type: application/json' -d '{}' \
  "http://127.0.0.1:8765/$board/api/phone" >/dev/null
echo "T3 Code: $t3_url  (pair a browser with: t3 pair --ttl 15m)"
echo "Kanvas:  https://$host:8443/$board/  (needs setup-tailnet.sh; also http://$host:8765/$board/)"
systemctl --user is-enabled --quiet t3-kanvas.timer || echo "Dispatch is off. After a manual run works, rerun with --poll."
