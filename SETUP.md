# Pocket Devbox setup and recovery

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

## Enable tr3x

Keep T3 Code and [tr3x](https://github.com/macnason/tr3x) on the VPS. Both clients use Rex. Keep T3 on loopback and leave T3 Connect disabled. This setup does not provide T3 mobile push notifications or T3 Connect public webhook URLs.

1. As the same Linux user, install the [T3 CLI](https://github.com/pingdotgg/t3code/blob/main/docs/user/install.md#command-line). Ensure `~/.local/bin` is on PATH and that at least one provider CLI is installed and signed in. Use a disposable checkout for the first test.
2. Start the [background service](https://github.com/pingdotgg/t3code/blob/main/docs/user/background-service.md) and add your project. Substitute its real path below.

```sh
t3 up --no-lan
t3 project add "$HOME/src/my-project"
cd ~/pocket-devbox
./setup-tr3x.sh
```

3. Verify that `tr3x doctor` reports a connected local T3 server and active sync. Confirm only `pocket-devbox.service` serves Rex. If setup fails, check `t3 service status`, `rex --autostart=false ls` and the user service logs privately. Avoid posting pairing links or diagnostics publicly.

[The bridge installer](setup-tr3x.sh) downloads tr3x 0.3.0 for Linux x86_64 or aarch64, checks SHA-256, disables tr3x automatic updates and runs the binary's installer. It updates the user's default Rex configuration and reloads Rex. The repository's Lua entry point loads the generated module from the user configuration directory. Skip the upstream shell installer because it manages a separate Rex service. Keep the generated files, credentials and T3 state outside this checkout.

For upgrades, review the new release and checksums before changing the pin. Test the T3 and Rex versions together. T3's desktop shortcuts, SnapShots and full diff interface are outside this workflow.

## Pair an iPhone and a Mac

- **iPhone** — In [Rex for iOS](https://www.superlogical.com/rex/docs/reference/ios-settings), sign in to Tailscale with the same account. Run `rex server tailscale pair` on Linux and scan the QR code, or add the exact HTTPS address under Remote Hosts. Store that address privately for recovery.
- **Any Mac** — Install Rex and Tailscale, sign in, then add the Linux HTTPS address as **cloud** in Remote Hosts. If your dotfiles already declare this host, skip manual registration. Select **cloud** before creating tabs. The Mac app uses its [bundled helper for actions](https://www.superlogical.com/rex/docs/reference/lua). Leave **Serve over Tailscale** off on the Mac.
- **Replacement Mac with my private dotfiles** — Use the same Apple Silicon account setup, clone the private dotfiles to `~/dotfiles` and run `./bootstrap.sh` there. Sign in to Tailscale, approve macOS prompts and launch Rex after the Linux peer is visible. If Rex opened before sign-in, run `rex config reload` on the Mac. Run `rex-work --check` and then `rex-work` to list existing cloud sessions. The private launcher discovers the owner’s named peer and never creates a local fallback session. The public checkout contains no private host address.

## Work and hand off

1. In Rex, choose **cloud → T3 Code**. Start a thread in a disposable project, select a provider and check the access mode before sending. Ask the agent to inspect a file and wait for instructions.
2. Disconnect SSH and put the Mac to sleep. On cellular, open Rex on the iPhone, select the same thread and use **Fit to This Device**. Ask a follow-up, review the response and test an approval with a harmless edit. Use `/model` to change models or `/snooze 1h` to defer a thread.
3. Reopen the thread on the Mac. Confirm both messages and the file change are there. Disconnect the client when leaving. Closing a tr3x tab settles the thread and can stop [PR watching](https://github.com/pingdotgg/t3code/blob/main/docs/user/source-control.md#linked-pull-requests-and-watching).
4. After testing the handoff and accounting for local work, turn off Mac sharing. Keep a plain Rex terminal available for recovery and server commands. The dashboard below is separate from the T3 Code session.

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

- **After logout or reboot** — Before using real projects, reboot the empty host and connect from the phone without logging into SSH. Open **T3 Code**, verify sync and send a test prompt. Check `loginctl show-user "$USER" -p Linger` and `systemctl --user status pocket-devbox pocket-tabs` if it fails. Inspect logs privately. [Session restore](https://www.superlogical.com/rex/docs/features/session-restore) can recover layout and supported agents. Arbitrary processes may need restarting.
- **Lost client** — Revoke the device in Tailscale and revoke exposed credentials. Reconnect from another signed-in device.
- **Lost server** — Push branches frequently. Schedule encrypted off-provider backups of unpushed files and required state, protect the recovery key separately and test a restore. Backups are not configured by this installer. Rebuild from this repository, restore files, enroll a fresh node after retiring the old one and reconnect both clients. Avoid running two copies of a saved Tailscale identity.

## Replace the VPS

Adding a Mac or iPhone only requires [client setup](#pair-an-iphone-and-a-mac). Follow these steps if the Linux host itself needs replacing.

1. Provision an Ubuntu 24.04 LTS VPS-3 in the OVHcloud control panel. The provider supplies the infrastructure (IaaS). This repository configures Rex on an existing Linux account.
2. [Install the prerequisites and run setup.sh](#set-up-the-linux-account). Retire the old Rex node before enrolling the replacement under the same name.
3. Reinstall the agent CLIs and authenticate again. Clone the pushed branches from GitHub and restore unpushed files from a verified encrypted backup. Keep the backup key and provider recovery codes accessible independently of the VPS and the original phone.
4. [Restore headless T3 and tr3x](#enable-tr3x), register the restored projects and verify provider access. Git alone does not preserve thread history.
5. Verify the new HTTPS address, update the paired clients if it changed and [test the handoff](#work-and-hand-off). Start fresh sessions as needed. A rebuild cannot recover running processes or files that were never pushed or backed up.
