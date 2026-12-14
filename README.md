# Paseo on Instabox: setup plan

**Reviewed 14 December 2026.** Run one [Paseo](https://github.com/getpaseo/paseo) daemon on an always-on [Instabox](https://instabox.sh/docs) machine. The Mac, iPhone and iPad are only clients, so any one of them can be off without stopping work.

**Status: not yet tested.** This plan was written from vendor documentation. No step has been run against a live machine. Both products change quickly, so check `--help` and the linked pages when a command behaves differently.

```mermaid
flowchart LR
  Mac["Mac · Paseo desktop"] --> Relay["Paseo relay · end-to-end encrypted"]
  Phone["iPhone · Paseo app"] --> Relay
  Tablet["iPad · Paseo app"] --> Relay
  Web["Any browser · app.paseo.sh"] --> Relay
  Daemon["Instabox machine · Paseo daemon"] -->|Outbound connection| Relay
  Daemon --> Agents["Claude Code · Codex · OpenCode with Z.ai · Antigravity"]
  Agents --> Repos["Repos and worktrees on /data"]
  Repos -->|Push| Git["GitHub"]
```

## Decisions

| Topic | Choice | Reason |
|---|---|---|
| Plan | Pilot on Free, then Pro for real use | Free always pauses when idle and enforces cooldowns that block every device |
| Size | 4 vCPU / 8 GB | The Instabox default, and the only Free size |
| Template | `agent-browser` | The default. Includes Claude Code, Codex, OpenCode and Docker |
| Client access | Paseo relay on every device | Same path for all three devices, with no VPN or open port |
| Paseo port 6767 | Never published | The relay uses an outbound connection |
| Source of truth | GitHub | Work must survive losing the machine |

Instabox machines are Firecracker microVMs rather than conventional VPS instances, but they run systemd and keep `/data` (including the home directory, `/data/home`) across pauses and stops.

### Free and Pro

| | Free | Pro |
|---|---|---|
| Price | $0 | $20/month, including $20 of usage |
| Idle pause | Fixed at 30 minutes | 5 to 30 minutes, or off |
| Maximum run | Starts at 2 hours, extends with use to 8 | Unlimited by default |
| Cooldown after a maximum run | 5–20 minutes, then 60–75, then 120–135 for back-to-back runs | None |
| Other limits | 1 machine, 20 GB disk. The API also documents a monthly hours limit without stating the number | 200 GB disk included |

At the listed rates ($0.004 per vCPU-hour, $0.00225 per GB-hour), 4 vCPU / 8 GB costs about $0.034/hour, or **about $25 for a 730-hour month** including the plan fee. A 2 vCPU / 4 GB machine stays within the included $20. Model usage, extra egress and taxes are separate.

## Before you start

- An Instabox account, a GitHub account with two-factor authentication, and subscriptions or API keys for the agents you want.
- A password manager and recovery codes that work from the iPhone or iPad alone.
- The Paseo desktop app on the Mac, and the Paseo app on the iPhone and iPad.
- One disposable private repository for the pilot.

The Mac is used for the first setup because the Instabox CLI is convenient there. Nothing afterwards depends on it. The Instabox dashboard has a browser terminal that can be used from the iPad or iPhone.

## 1. Create the machine

On the Mac:

```bash
npx instabox@latest
instabox create --name devbox
instabox exec devbox -- uname -a
```

The first command signs you in, installs the CLI and adds Instabox skills to local coding agents. To install only the CLI, use `npm install -g instabox` and sign in with `instabox login`.

## 2. Install Paseo as a service

1. In the Instabox dashboard, open `devbox`, then **Integrations → Paseo**.
2. Select **Create SSH token**, then **Set up Paseo**.
3. Check the service from the Mac:

```bash
instabox exec devbox -- systemctl is-active paseo-instabox
instabox exec devbox -- systemctl is-enabled paseo-instabox
instabox exec devbox -- systemctl cat paseo-instabox
```

Expect `active` and `enabled`. If not, select **Set up again** in the dialog.

Read the unit file before continuing. Note its `User`, its `PASEO_HOME` if set, its listen address and the path of the `paseo` binary. **Every `paseo` command below must run as that user and against that home.** If the home is not `~/.paseo`, add `--home <path>`. If `paseo` is not on `PATH`, use the full path from the unit.

## 3. Set a password and enable the relay

Do this before adding any device, so that each one stores the right password.

```bash
instabox ssh devbox
```

On the machine:

```bash
paseo daemon set-password
sudo systemctl restart paseo-instabox
paseo daemon status
ss -ltn | grep 6767
```

Save the password in your password manager. The listener should be on `127.0.0.1`. Then enable the relay and print a pairing code:

```bash
paseo daemon pair --relay
```

**Treat the QR code and link as credentials.** Do not paste them into chat, issues or this repository.

Confirm on the Mac that nothing is published:

```bash
instabox port ls devbox
```

## 4. Pair all three devices

| Device | Steps |
|---|---|
| iPhone | Scan the QR code in the Paseo app, then enter the daemon password |
| iPad | The same, or choose **Paste pairing link** |
| Mac | Add the host with the pairing link, then enter the daemon password |
| Browser fallback | Open `app.paseo.sh` and add the host with the pairing link |

Name the host `devbox` everywhere. **The Mac app also starts its own local daemon.** Work started on that local host stops when the Mac does, so check that `devbox` is selected before starting an agent.

Once the Mac works through the relay, the SSH token from step 2 is no longer needed. Anyone holding it can open a shell, so revoke it:

```bash
instabox ssh-token --revoke devbox
```

This revokes every SSH token for the machine. `instabox ssh` uses short-lived certificates instead of these tokens.

## 5. Sign in to the agents

Run these on the machine, as the Paseo service user. Complete browser sign-ins on whichever device is convenient.

| Agent | Sign-in | Notes |
|---|---|---|
| Claude Code | `claude`, then follow the prompt | Confirm the intended account |
| Codex | `codex login --device-auth` | Device sign-in may need enabling in ChatGPT security settings |
| OpenCode + Z.ai | `opencode auth login`, then **Z.AI Coding Plan** or **Z.AI** | Paseo needs 2.0.10 or later if you use OpenCode 2 |
| Antigravity | Install [`agy`](https://antigravity.google/docs/getting-started?tab=cli) 1.5.1 or later, then see below | Not listed among the template's agents |

**Antigravity keeps separate sign-ins for SSH sessions and background services.** Paseo runs as a service, so sign in without the SSH variables:

```bash
env -u SSH_CONNECTION -u SSH_CLIENT -u SSH_TTY agy
```

If that fails because no system keyring is available, sign in with plain `agy` over SSH. Then merge this into Paseo's `config.json` so that it uses the SSH sign-in, and run `paseo reload`:

```json
{
  "agents": {
    "providers": {
      "antigravity": {
        "env": { "SSH_CONNECTION": "paseo" }
      }
    }
  }
}
```

In Paseo, open **Settings → Providers** on `devbox` and run the diagnostic report for each agent. Antigravity defaults to **Full access**. Choose **Default** if you want approval prompts.

## 6. Connect GitHub

Create a fine-grained personal access token limited to the repositories you need, with an expiry date. Grant **Contents: read and write**, plus **Pull requests: read and write** if agents should open pull requests. Protect `main` on GitHub.

On the machine, run `gh auth login`, choose GitHub.com, HTTPS and **Paste an authentication token**. Then:

```bash
gh auth setup-git
git config --global user.name "YOUR NAME"
git config --global user.email "YOUR GITHUB NOREPLY ADDRESS"
mkdir -p ~/repos
git clone https://github.com/OWNER/REPO.git ~/repos/REPO
```

**Why not Instabox Secrets?** They keep the real key off the machine, but only login shells receive them. Systemd services do not, so agents started by Paseo would not see them by default. Adding them to the service is a possible later improvement and needs its own test.

In Paseo, add `~/repos/REPO` as a project and start each task in a new worktree.

## 7. Pilot on Free

Wait for the machine to pause itself after 30 idle minutes. **A message sent in Paseo does not wake it**, because the daemon is paused too. Open the machine's **Files** tab in the dashboard, wait for it to run, then return to Paseo. A machine you paused yourself needs **Resume** instead.

Run these checks with the disposable repository:

| Check | Pass condition |
|---|---|
| Mac independence | Start a task from the Mac and shut the Mac down. The task continues |
| iPhone | On cellular, follow up in the same conversation and answer an approval |
| iPad | Open the same conversation, review the diff and push a branch |
| Browser | `app.paseo.sh` shows the same conversation |
| Agents | Claude Code, Codex, OpenCode with a GLM model, and Antigravity each report the expected directory and branch |
| Long task | An agent that waits silently on a model for a long time is not paused midway |
| Reboot | After `instabox exec devbox -- sudo reboot`, all devices reconnect without a manual step |
| Exposure | `instabox port ls devbox` lists no published Paseo port |
| Memory | `free -h` shows headroom while your real build and tests run |

Stop here if any check fails. Do not work around a failure by publishing port 6767.

## 8. Move to Pro and keep it on

Upgrade in the dashboard under **Billing**, then:

```bash
instabox auto-suspend devbox 0
instabox max-run devbox -1
instabox get devbox
```

Confirm that the idle pause is off and the maximum runtime is unlimited. Review the spending limit in **Billing**: set it high enough for a full month, because reaching it can block the machine.

Leave the machine untouched overnight, then open Paseo from the iPhone on cellular. It should connect without visiting the dashboard.

## 9. Back up

1. **Push work to GitHub often.** Unpushed work exists on one machine at one provider.
2. Save a snapshot after setup and before major upgrades:

```bash
instabox exec devbox -- sync
instabox snapshot save devbox --name devbox-2026-12-14
instabox snapshot ls
```

Snapshots contain agent sign-ins and Git credentials. They stay with the same provider, so they do not replace GitHub. `instabox restore devbox --snapshot NAME` **erases everything on the machine since that snapshot**. Do not run a second machine from the same snapshot while the first is running, because both would carry the same Paseo identity.

Test recovery once: create a fresh machine, repeat steps 2 to 6 and confirm that you can continue from GitHub alone.

## Security

- **The machine is the security boundary.** Agents have passwordless `sudo` in the default setup and can read every credential on it. Worktrees separate files, not access.
- Use a separate machine for projects that must not see each other.
- Keep production credentials, cloud administrator keys and your password vault token off the machine.
- Use spending limits on model API keys.
- For untrusted code, use a separate machine with an [outbound network policy](https://instabox.sh/docs/security/network-policy.md).

**If a device is lost:** change the daemon password and restart the service. Revoke the GitHub token, and the Instabox and agent sessions that device could reach. Then reconnect the remaining devices.

**If the machine may be compromised:** pause it, revoke every credential it held, and build a new one from GitHub. Do not restore a recent snapshot.

## Troubleshooting

| Symptom | Check |
|---|---|
| All devices offline | Machine state in the dashboard, then billing and cooldown status |
| Machine runs, devices offline | `systemctl status paseo-instabox`, then `paseo daemon status` |
| One device offline | Its stored password, then pair it again |
| Agent missing in Paseo | Diagnostic report. The service may have a different `PATH` from your shell |
| Agent signed out only in Paseo | Sign-in was done as another user, or see the Antigravity note above |
| Task stopped with the Mac | It was started on the Mac's local host instead of `devbox` |
| No iOS notifications | Confirm that the relay is enabled. Direct connections have an [open issue](https://github.com/getpaseo/paseo/issues/11517) |

## Open risks

- Instabox is new: its npm package was first published in October 2026. No independent reviews were found, and its terms have not been reviewed here. Read them before storing private code.
- The dashboard's Paseo setup does not document the service user, the home directory or how Paseo is updated. Step 2 checks the first two.
- Work that needs macOS, such as Xcode builds, cannot run on this Linux machine.

**Exit path:** the design does not depend on Instabox. On any always-on Linux VPS, install the agents, run `npm install -g @getpaseo/cli`, run Paseo as a service and repeat steps 3 to 6.

## Sources

- Instabox: [Paseo guide](https://instabox.sh/docs/use-cases/ade/paseo.md), [auto-pause and max-run](https://instabox.sh/docs/machines/auto-pause.md), [pricing](https://instabox.sh/docs/account/pricing.md), [SSH](https://instabox.sh/docs/access/ssh.md), [Secrets](https://instabox.sh/docs/security/secrets.md), [snapshots](https://instabox.sh/docs/machines/snapshots.md)
- Paseo: [connectivity](https://github.com/getpaseo/paseo/blob/main/public-docs/connectivity.md), [security](https://github.com/getpaseo/paseo/blob/main/public-docs/security.md), [CLI](https://github.com/getpaseo/paseo/blob/main/public-docs/cli.md), [Antigravity](https://github.com/getpaseo/paseo/blob/main/public-docs/supported-providers/antigravity.md), [OpenCode](https://github.com/getpaseo/paseo/blob/main/public-docs/supported-providers/opencode.md)
