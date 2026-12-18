# Pocket Devbox setup and recovery

## Set up the Linux account

1. Provision an always-on Linux host with systemd, persistent home storage, a regular user and key-based SSH. Keep a provider console and recovery codes accessible from the phone. Restrict administrative access and leave public Rex ports closed.
2. Install Git, GitHub CLI, Python 3 with curses and Node.js 20+ on the service PATH. Install the standalone Rex binary at `/usr/local/bin/rex` with `curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh -s -- --tarball` from the admin account. See the [Rex Linux instructions](https://www.superlogical.com/rex/docs/linux/installation). This project provides its own user services. Skip the default Rex socket installer.
3. Work as the development user, either over SSH or from an admin account with `sudo -u USER -i` after `sudo loginctl enable-linger USER`. Run the following commands.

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

## Run t3-kanvas

T3 Code and [t3-kanvas](https://github.com/Klaudioz/t3-kanvas) run as the development user and listen only on loopback. The host's own Tailscale node publishes them to your tailnet. Rex's embedded node serves only Rex. Do not forward their ports over SSH, and keep public ports closed. Rex does not open a tab per T3 thread: open T3 in a browser instead.

1. From the admin account, join the host to the tailnet under your own account. [The script](setup-tailnet.sh) installs Tailscale if needed, prints a sign-in link on the first run and publishes T3 at `https://HOST.TAILNET.ts.net` and Kanvas at `https://HOST.TAILNET.ts.net:8443/BOARD/`. Serve settings persist across reboots.

```sh
~/pocket-devbox/setup-tailnet.sh HOST   # or from a copy in the admin account
```

2. As the development user, install the [T3 CLI](https://github.com/pingdotgg/t3code/blob/main/docs/user/install.md#command-line) in `~/.local/bin`, sign in to a provider and clone each project to `~/src`. Then run the controller setup. On the first run it stops after creating `~/t3-kanvas/config.toml`. Edit it as the [t3-kanvas setup](https://github.com/Klaudioz/t3-kanvas#setup) describes, create the board with `kanvas init` and run it again.

```sh
cd ~/pocket-devbox
./setup-t3-kanvas.sh
t3 project add "$HOME/src/my-project"
```

[The controller setup](setup-t3-kanvas.sh) starts [headless T3](systemd/t3-kanvas-server.service) on `127.0.0.1:3773`, clones t3-kanvas to `~/t3-kanvas` with its tested venv, installs its units and starts the board and the hourly upgrader. It sets `t3_url` in every controller configuration to the tailnet address and opens Kanvas's own listener on the host's tailnet address, which also admits the HTTPS address. Use the HTTPS address on a phone. It keeps any t3-kanvas unit edited on the host, such as a board service that serves more projects, and says so. Rerun it with `--poll` to start automatic dispatch once a manual run works.

3. Pair each browser with T3 once: run `t3 pair --ttl 15m --label DEVICE` and open `https://HOST.TAILNET.ts.net/pair#token=TOKEN` on that device. Revoke old browsers with `t3 auth session`.

Kanvas has no password: every peer that reaches the host can edit every open board, and an edit can start agent runs. Keep the tailnet owner-only or restrict the host with Tailscale access rules.

## Pair an iPhone and a Mac

- **iPhone** — In [Rex for iOS](https://www.superlogical.com/rex/docs/reference/ios-settings), sign in to Tailscale with the same account. Run `rex server tailscale pair` on Linux and scan the QR code, or add the exact HTTPS address under Remote Hosts. Store that address privately for recovery.
- **Any Mac** — Install Rex and Tailscale, sign in, then add the Linux HTTPS address as **cloud** in Remote Hosts. If your dotfiles already declare this host, skip manual registration. Select **cloud** before creating tabs. Open T3 and Kanvas in a browser at their tailnet addresses. The Mac app uses its [bundled helper for actions](https://www.superlogical.com/rex/docs/reference/lua). Leave **Serve over Tailscale** off on the Mac.
- **Replacement Mac with my private dotfiles** — Use the same Apple Silicon account setup, clone the private dotfiles to `~/dotfiles` and run `./bootstrap.sh` there. Sign in to Tailscale, approve macOS prompts and launch Rex after the Linux peer is visible. If Rex opened before sign-in, run `rex config reload` on the Mac. Run `rex-work --check` and then `rex-work` to list existing cloud sessions. The private launcher discovers the owner’s named peer and never creates a local fallback session. The public checkout contains no private host address.

## Work and hand off

1. In Rex, choose **cloud** and open a session in a disposable project. Start an agent CLI there, or start a thread in T3 in the browser. Ask the agent to inspect a file and wait for instructions.
2. Disconnect SSH and put the Mac to sleep. On cellular, open Rex on the iPhone, select the same session and use **Fit to This Device**, or open the same T3 thread in Safari. Ask a follow-up, review the response and test an approval with a harmless edit.
3. Reopen the session or thread on the Mac. Confirm both messages and the file change are there. Disconnect the client when leaving.
4. After testing the handoff and accounting for local work, turn off Mac sharing. Keep a plain Rex terminal available for recovery and server commands. 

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

- **After logout or reboot** — Before using real projects, reboot the empty host and connect from the phone without logging into SSH. Open a cloud session in Rex and T3 in the browser, then send a test prompt. Check `tailscale status`, `loginctl show-user "$USER" -p Linger` and `systemctl --user status pocket-devbox pocket-tabs` if it fails. Inspect logs privately. [Session restore](https://www.superlogical.com/rex/docs/features/session-restore) can recover layout and supported agents. Arbitrary processes may need restarting.
- **Lost client** — Revoke the device in Tailscale and revoke exposed credentials. Reconnect from another signed-in device.
- **Lost server** — Push branches frequently. Schedule encrypted off-provider backups of unpushed files and required state, protect the recovery key separately and test a restore. Backups are not configured by this installer. Rebuild from this repository, restore files, enroll a fresh node after retiring the old one and reconnect both clients. Avoid running two copies of a saved Tailscale identity.

## Replace the VPS

Adding a Mac or iPhone only requires [client setup](#pair-an-iphone-and-a-mac). Follow these steps if the Linux host itself needs replacing.

1. Provision an Ubuntu 26.04 LTS VPS-3 in the OVHcloud control panel. The provider supplies the infrastructure (IaaS). This repository configures Rex on an existing Linux account.
2. [Install the prerequisites and run setup.sh](#set-up-the-linux-account). Retire the old Rex and host nodes before enrolling replacements under the same names.
3. Reinstall the agent CLIs and authenticate again. Clone the pushed branches from GitHub and restore unpushed files from a verified encrypted backup. Keep the backup key and provider recovery codes accessible independently of the VPS and the original phone.
4. [Run setup-tailnet.sh and setup-t3-kanvas.sh](#run-t3-kanvas), restore the controller configurations and boards, register the projects, pair the browsers again and verify provider access. Git alone does not preserve thread history.
5. Verify the new HTTPS address, update the paired clients if it changed and [test the handoff](#work-and-hand-off). Start fresh sessions as needed. A rebuild cannot recover running processes or files that were never pushed or backed up.
