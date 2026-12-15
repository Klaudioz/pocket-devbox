# Pocket Devbox

One always-on Linux host runs Rex Server, the working trees, shells and coding agents. The iPhone and Mac connect to that same host over Tailscale. Either client can disappear without taking the other offline.

**Deployment status** — Configuration and setup scripts are available. A live Linux deployment, phone handoff and replacement Mac restore still need verification.

## Pick a host

For one developer using hosted models, start with VPS-3. Choose dedicated hardware if concurrent builds and containers consistently need more RAM or predictable CPU access. Compare network responsiveness from both Wi-Fi and cellular before committing to a region.

| OVHcloud worldwide listing, 15 Dec 2026 | Resources | Starting price |
| --- | --- | --- |
| [VPS-3](https://www.ovhcloud.com/en/vps/) | 6 vCores, 12 GB RAM, 100 GB NVMe, weekly backup | $12.32/month |
| [Kimsufi KS-1 bare metal](https://eco.ovhcloud.com/en/kimsufi/) | Xeon D-1520, 4 cores / 8 threads, 32 GB RAM, dual disks from 2 × 480 GB | $18.80/month plus $18.80 setup, listed as coming soon |

Check regional pricing, stock, taxes and commitment at checkout. On bare metal, configure disk mirroring and monitor disk health. Keep an independent encrypted backup on either plan. A single host is a single point of failure.

## Set up the Linux account

1. Provision an always-on Linux host with systemd, persistent home storage, a regular user and key-based SSH. Keep a provider console and recovery codes accessible from the phone. Restrict administrative access and leave public Rex ports closed.
2. Install Git, GitHub CLI, Python 3 with curses and Node.js 20+ on the service PATH. Follow the [Rex Linux tarball instructions](https://www.superlogical.com/rex/docs/linux/installation) for a standalone binary at `/usr/local/bin/rex`. This project provides its own user services. Skip the default Rex socket installer.
3. Sign in over SSH as the development user and run the following commands.

```sh
git clone https://github.com/Klaudioz/pocket-devbox.git ~/pocket-devbox
cd ~/pocket-devbox
./setup.sh
rex --autostart=false server status
```

[Setup](setup.sh) checks prerequisites, pins [Rex extensions](https://github.com/luongnv89/rex-extensions), checks the Lua configuration, enables lingering and starts [Rex](systemd/pocket-devbox.service) with a [tab watcher](systemd/pocket-tabs.service). The checkout must stay at `~/pocket-devbox`. The service reads [init.lua](rex/init.lua) through `REX_CONFIG`. Existing sessions stay running when setup is repeated. After upgrades, save work before restarting the service.

4. Enable MagicDNS and HTTPS certificates on the tailnet. Follow the private sign-in link from server status. Enroll the embedded Rex node as **pocket-devbox** under your own account, untagged, with the default owner-only access. Confirm the assigned HTTPS address in server status. Resolve duplicate names before pairing. See [Rex remote access](https://www.superlogical.com/rex/docs/linux/remote-access).
5. Authenticate GitHub on Linux with `gh auth login`, then verify `gh auth status` and push a disposable branch. Install and sign in to the agent CLIs you actually use in this account. Test them from a Rex shell with SSH disconnected. Keep credentials scoped to the projects on this host. Agents running as this user can read its files.
6. Clone your projects on Linux. Push any outstanding Mac changes first, including work on side branches. Transfer ignored files and secrets separately if needed. Local processes, stashes and agent histories do not move with a clone.

## Pair an iPhone and a Mac

- **iPhone** — In [Rex for iOS](https://www.superlogical.com/rex/docs/reference/ios-settings), sign in to Tailscale with the same account. Run `rex server tailscale pair` on Linux and scan the QR code, or add the exact HTTPS address under Remote Hosts. Store that address privately for recovery.
- **Any Mac** — Install Rex and Tailscale, sign in, then add the Linux HTTPS address as **cloud** in Remote Hosts. If your dotfiles already declare this host, skip manual registration. Select **cloud** before creating tabs. The Mac app uses its [bundled helper for actions](https://www.superlogical.com/rex/docs/reference/lua). Leave **Serve over Tailscale** off on the Mac.
- **Replacement Mac with my private dotfiles** — Use the same Apple Silicon account setup, clone the private dotfiles to `~/dotfiles` and run `./bootstrap.sh` there. Sign in to Tailscale, approve macOS prompts and launch Rex after the Linux peer is visible. If Rex opened before sign-in, run `rex config reload` on the Mac. Run `rex-work --check` and then `rex-work` to list existing cloud sessions. The private launcher discovers the owner’s named peer and never creates a local fallback session. The public checkout contains no private host address.

## Work and hand off

1. On the Mac, create a session under **cloud** or run `rex -S cloud new project`. In that terminal run `hostname`, enter the Linux checkout and start the agent. Use a plain session on a small screen.
2. Test with `sleep 60 && echo finished`. Disconnect SSH and shut the Mac lid. On cellular, open the same session on the phone and check the output. Edit a disposable file there.
3. Reopen that session on the Mac and check the file and scrollback. There is no sync step. Closing a client preserves work. Killing a session ends its processes.
4. Once this works and all local work is accounted for, turn off Mac sharing and remove its old host entry from other devices. Keep **cloud** as the sole workspace.

### Optional dashboard

The private Mac launcher accepts `rex-work --new project /absolute/linux/project/path`. The server also supports the following actions from a Rex terminal on Linux.

```sh
rex do github_panel
rex do subscription_usage
```

Cmd-Shift-G toggles GitHub, Cmd-Shift-U toggles usage and Cmd-Option-U toggles mcc when the Mac has the matching action bindings. New app tabs in dashboard sessions inherit the panels. The [usage strip](rex/usage.py) uses optional mcc and CodexBar CLIs. Missing providers show as unavailable. It can read the Linux user's OpenCode credentials for Z.ai. Keep auth files, logs, generated output and screenshots outside Git.

### Optional local Mac development

For workflows requiring Xcode or another Mac-only tool, select the Mac's local host explicitly. This creates a separate workspace that depends on the Mac staying available. Push the branch before switching back to Linux. The cloud workflow needs no Mac-hosted sessions.

## Recovery checks

- **After logout or reboot** — Before using real projects, reboot the empty host and connect from the phone without logging into SSH. Check `loginctl show-user "$USER" -p Linger` and `systemctl --user status pocket-devbox pocket-tabs` if it fails. Inspect logs privately. [Session restore](https://www.superlogical.com/rex/docs/features/session-restore) can recover layout and supported agents. Arbitrary processes may need restarting.
- **Lost client** — Revoke the device in Tailscale and revoke exposed credentials. Reconnect from another signed-in device.
- **Lost server** — Push branches frequently. Schedule encrypted off-provider backups of unpushed files and required state, protect the recovery key separately and test a restore. Backups are not configured by this installer. Rebuild from this repository, restore files, enroll a fresh node after retiring the old one and reconnect both clients. Avoid running two copies of a saved Tailscale identity.
