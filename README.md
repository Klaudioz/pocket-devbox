# Pocket Devbox · Rex on Mac and Linux

Start a coding agent on the host that should keep running it. Choose the **Mac** for the custom Nushell dashboard and macOS tools. Choose **cloud** for work you want to pick up from an iPhone or iPad while the Mac is asleep.

| Host | What runs there | Status on 15 December 2026 |
| --- | --- | --- |
| Mac | Bundled Rex Server 1.0.1, local checkouts and dashboard | Running with owner-only Tailscale access |
| Cloud | A second personal Rex Server, Linux checkouts and agent CLIs | Proposed setup below, untested on a live VM |

Each server owns its sessions, files and credentials. Pairing another device gives it access to that server. To move work between hosts, push the branch, pull it on the other host and start a new session there.

## The Mac setup

In **Rex → Settings → Server**, sign in to Tailscale and enable both **Serve over Tailscale** and **Limit access to your Tailscale account**. Leave **Tags** empty. Select **Pair** to connect a device to the Mac. The remote address on this screen belongs to the Mac and requires the Mac to be awake.

The Mac uses Nushell, vertical tabs, 19 pt text and copy on select. AeroSpace puts Rex on workspace 1. Option-G brings it forward.

```sh
rex-work ~/src/my-project
```

`rex-work` is a custom launcher in my private dotfiles. It opens a fresh persistent session with a shell, GitHub panel and subscription usage strip. In a dashboard session, tabs opened with Cmd-T or **+** get both panels. Plain sessions and layouts created through the CLI stay unchanged.

| Shortcut | Action |
| --- | --- |
| Cmd-Shift-G | Toggle GitHub. Press Tab inside the panel to switch between issues and pull requests. |
| Cmd-Shift-U | Toggle subscription usage below the terminal. Press r inside the strip to refresh. |
| Cmd-Option-U | Toggle the mcc system and account panel. |
| Cmd-D | Split the current tab. |
| Cmd-[ / Cmd-] | Cycle through panes. |
| Cmd-1 through Cmd-9 | Select a tab in sidebar order. |

The Mac's `~/.config/rex/init.lua` links to `rex/init.lua` in the dotfiles. It loads the GitHub and mcc [Rex extensions](https://github.com/luongnv89/rex-extensions), invokes `rex/usage.py` and starts `rex/new-tabs.lua`. The Mac launcher uses `open -a Rex`. On a stock installation, use `rex new work` for a plain session.

Local agent commands include `claude-rex` for Claude Code's classic renderer, `codex`, `agx` for Antigravity and `opencode`. For Z.ai, select a `zai-coding-plan` model in OpenCode.

## Set up the cloud host

Use a fresh, always-on Linux VM with systemd, persistent home storage and SSH access. Disable idle suspension if the provider offers it. A suspended VM cannot answer a Rex connection. Use a regular Linux account for the server and the agents.

### 1. Start Rex at boot

On the VM, follow the [Linux installation guide](https://www.superlogical.com/rex/docs/linux/installation) using the **tarball** option for a standalone binary. Verify that `command -v rex` returns `/usr/local/bin/rex`, or adjust the path below.

This setup uses one systemd user service to start the embedded Tailscale node at boot, before any client connects. Skip `rex server install` when using this unit to avoid competing services.

Create `~/.config/systemd/user/pocket-devbox.service` under the Linux account, creating the parent directories if needed.

```ini
[Unit]
Description=Personal Rex Server for Pocket Devbox

[Service]
ExecStart=/usr/local/bin/rex server run --tailscale --tailscale-hostname pocket-devbox
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
```

Run these commands on the VM. Lingering keeps the user service running after the last SSH logout.

```sh
loginctl enable-linger
loginctl show-user "$USER" -p Linger
systemctl --user daemon-reload
systemctl --user enable --now pocket-devbox.service
systemctl --user is-active pocket-devbox.service
rex --autostart=false server status
```

Expect `Linger=yes` and `active`. If startup fails, inspect `journalctl --user -u pocket-devbox.service -b`. Keep logs private because they can include a sign-in link.

### 2. Pair the clients

1. Enable MagicDNS and HTTPS certificates on the tailnet. Rex's [built-in Tailscale integration](https://www.superlogical.com/rex/docs/linux/remote-access) registers the VM's Rex Server as its own device.
2. Open the sign-in link from the VM's server status and use the same Tailscale account as on the Mac. Keep the node untagged and retain the owner-only default. No public Rex port is needed.
3. Run `rex server status` again on the VM. Once HTTPS is ready, copy its actual URL. On the Mac, connect Tailscale and replace the example URL below.

```sh
rex hosts add cloud https://pocket-devbox.example.ts.net
rex -S cloud whoami
rex -S cloud ls
```

4. On the iPhone and iPad, connect Tailscale with the same account. Run `rex server tailscale pair` on the **VM** and scan the QR code in Rex on each device. Keep the Mac and cloud entries distinct.

### 3. Verify that work survives a disconnect

From the Mac, create a session on the VM.

```sh
rex -S cloud new smoke-test
```

Open **cloud → smoke-test** in Rex. Run `hostname` and then `sleep 60 && echo finished` inside that terminal. Log out of SSH, disconnect the Mac and open the same session on the phone over cellular with Tailscale connected. Check for the VM hostname and the completed output. Repeat from the iPad.

Before starting real work, reboot the empty VM and check that the phone can reconnect without an SSH login. This tests automatic startup. Running processes can be lost during a reboot.

## Daily workflow

Clone the project on the VM, install the Linux versions of the agents you use and authenticate as the service account. Start with a disposable repository and limited credentials. The Mac's dashboard scripts, keychain and agent sign-ins stay on the Mac.

Create a session with `rex -S cloud new project` from the Mac, or open a terminal under **cloud** on a paired device. Change into the VM checkout and start the agent there. Reopen that session from any paired device to continue. Push commits regularly so the project can be recovered if the VM is lost.
