# Paseo on Instabox: setup plan

**In this README:** [Paseo on Instabox](#paseo-on-instabox-setup-plan) (recommended) · [VM Bridge + E2B with T3 Code and OpenCode](#vm-bridge--e2b-with-t3-code-and-opencode) (earlier, more complex alternative)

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

---

# VM Bridge + E2B with T3 Code and OpenCode

**Mobile access during a home outage · 13 December 2026** — Host the VM Bridge controller independently of your home network. Pair your iPhone before an outage. With cellular data and the cloud services available, the phone can send a message to wake E2B while every computer at home is off. Only E2B sandboxes doing work or waiting to pause consume running compute. Keep Claude Code, Codex, OpenCode with Z.ai and Antigravity available as separate choices, subject to the Antigravity limitation below.

## Recommended architecture · Google Cloud e2-micro behind Tailscale

```mermaid
flowchart TD
  Phone["iPhone · 4G or 5G"] --> Mesh["Tailscale"]
  Laptop["Laptop"] --> Mesh
  Mesh -->|Private HTTPS| VPS["Google Cloud e2-micro · 1 GB · VM Bridge"]
  VPS -->|Create, pause, resume| API["E2B lifecycle API"]
  API --> Sandbox["On-demand E2B sandbox"]
  VPS -->|Token-protected preview| Sandbox
  Sandbox --> T3["T3 Code and Git worktrees"]
  T3 --> Claude["Claude Code"]
  T3 --> Codex["Codex"]
  T3 --> Open["OpenCode"]
  T3 -.-> Google["Antigravity if available"]
  Open --> ZAI["Z.ai GLM"]
```

Keep the e2-micro online to receive messages while E2B sleeps. Compile the controller once on a separate computer. Run only VM Bridge, Tailscale and essential OS services on the VM. This is an unbenchmarked sizing target. The coding agents, repository builds and tests run on E2B. Tailscale Serve forwards private HTTPS to VM Bridge on 127.0.0.1:3774. Deny unsolicited public inbound traffic at the VPS firewall. The VPS uses outbound connections to E2B. No device at home needs to be online.

| Controller location | iPhone connection | Security and availability |
|---|---|---|
| **A. Google Cloud e2-micro** | T3 mobile through Tailscale over cellular | Choose for private controller ingress. Keep the VPS running and let E2B pause. No home exit node, subnet router or home DNS dependency. |
| **B. Cloudflare Workers** | T3 mobile over cellular HTTPS | No rented VPS or home host. Public authenticated controller endpoint. Cloudflare holds the controller state and decryption capability. |

Choose one controller before creating workers. These are alternatives, not replicas. The Worker route does not require Cloudflare Tunnel, T3 Connect or a home network. The Tailscale route keeps the controller private, but E2B preview URLs still require the separate patch below. If all public addresses are forbidden, use the direct VPS alternative without E2B.

**Outage prerequisites** — Keep repository changes on the cloud worker or pushed to a private remote. A file stored only on a powered-off Mac is unavailable. Check that 1Password, MFA, recovery codes and the Git host work independently on the phone. Move required databases, development APIs and private dependencies off the home LAN or use hosted test substitutes. Keep a charged power bank. Neither design compensates for a cellular or cloud outage.

## E2B pilot

**Security decision · source reviewed December 13, 2026.** Stock VM Bridge 1.1.33 uses public E2B preview URLs with application authentication. For this pilot, use the patched controller below. E2B private previews enforce an extra token check at the provider edge. The HTTPS endpoint remains internet-addressable. If the requirement is zero internet-addressable worker endpoints, use the direct Tailscale deployment later in this guide.

### What the code does

| Component | Verified behavior |
|---|---|
| [VM Bridge E2B adapter](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/providers/e2b.ts#L40-L75) | Passes an API key and autoPause. It omits the private preview option. The sized provider inherits these options. |
| [Pinned dependency](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/package.json) | VM Bridge uses [@opencoredev/sandbox-sdk 1.2.0](https://www.npmjs.com/package/@opencoredev/sandbox-sdk/v/1.2.0). Its E2B provider defaults public to true. Setting public to false sends network.allowPublicTraffic=false, checks the returned policy and token, and supplies the e2b-traffic-access-token preview header. |
| [E2B upstream tests](https://github.com/e2b-dev/E2B/blob/2a6afdcb96a522c57da8598f0e564f348af7cf79/packages/js-sdk/tests/sandbox/network.test.ts#L130-L170) | E2B tests the private traffic option and token. Changing the official JS SDK alone would not change the VM Bridge adapter. |
| VM Bridge forwarding | [T3 requests and sockets](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/vm/backend.ts#L55-L134), [OpenCode](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/vm/opencode.ts#L348) and the [dev relay](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/fleet.ts#L1573) carry preview headers. Retain their existing application credentials. |

**Test scope.** The dependency archive matched the lockfile SHA-512. With mocked E2B HTTP responses, the unmodified options produced no ingress policy or preview header. With public set to false, the same package requested private traffic and returned the expected header. This checks the provider package only. No live sandbox, end-to-end connection or wake cycle was tested.

### Plan and sizing

Check your plan, session limits and spending controls in the [E2B dashboard](https://e2b.dev/dashboard) before starting. Third-party model usage is billed separately.

### Estimate on-demand usage

Only the self-hosted controller needs to stay reachable for remote requests. The [VM Bridge scheduler](https://github.com/vkpdeveloper/vmbridge) can share a worker across repositories, pause an idle worker and wake it on the next message. Do not assume dedicated machines per project. For the first test use one repository and one worker. If isolation is required, verify distinct worker IDs before adding another project.

[E2B charges for running seconds](https://e2b.dev/pricing). Start counting at launch or resume and stop at pause or termination. Count startup, tool execution and the idle wait before pause. Count overlapping work on a shared sandbox once and separate running sandboxes individually. [Paused sandboxes](https://docs.e2b.dev/sandbox/persistence) retain state without accruing running CPU and RAM charges.

| Size | vCPU / GiB | Per running hour | 30 min/day × 20 days | 2 h/day × 20 days | 4 h/day × 20 days |
|---|---:|---:|---:|---:|---:|
| Small | 2 / 2 | $0.1332 | $1.33 | $5.33 | $10.66 |
| **Medium** | **4 / 4** | **$0.2664** | **$2.66** | **$10.66** | **$21.31** |
| Large | 8 / 8 | $0.5328 | $5.33 | $21.31 | $42.62 |

Example for Medium over 20 workdays with three separate daily sessions. Assume each runs for 15 minutes of work plus 5 minutes of startup and idle time. That is 20 total running hours, or **$5.33**. The [default idle setting](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/settings.ts#L92) is five minutes. Startup, background work, scheduled jobs and the timing of the idle check can change the actual duration. Measure the time from your final message to the paused state in E2B. If the worker stays awake unexpectedly, check running tasks and the controller before leaving it unattended.

Rates checked December 13, 2026. Multiply total running seconds by (vCPU × $0.000014 + GiB × $0.0000045). Compare your first day's project usage to this estimate. Account separately for any storage or plan fees and third-party model calls. Hobby lists sessions up to one hour and Pro up to 24 hours.

### 1. Prepare the controller source once

1. In your E2B workspace, use **Choose a project** to create a dedicated project such as vmbridge-pilot. Create a project API key and save it in 1Password. Keep it out of the Git checkout, worker environment and chat. Use a separate low-limit Z.ai key for the model.
2. Use your Mac or a temporary build machine for both options. Do not compile on the e2-micro. Install Git, Python 3 and [Bun](https://bun.sh/) 1.4.4 or compatible. Prepare a clean checkout. The one-time build machine can be switched off after deployment. Avoid the unmodified one-click deploy because this guide needs the private-preview change.

```bash
(
  set -eu
  umask 077
  git clone https://github.com/vkpdeveloper/vmbridge.git "$HOME/vmbridge-private"
  cd "$HOME/vmbridge-private"
  git checkout --detach c57fdeb32c252d0841caae4b7812d99dd192bc86
  python3 - <<'PATCH'
from pathlib import Path
p = Path("apps/server/src/providers/e2b.ts")
src = p.read_text()
old = 'autoPause: true };'
if src.count(old) != 1:
    raise SystemExit("Unexpected adapter revision. Review before editing.")
p.write_text(src.replace(old, 'autoPause: true, public: false };'))
PATCH
  git diff --check
  git diff -- apps/server/src/providers/e2b.ts
  bun install --frozen-lockfile
  bun run typecheck
  bun run build
  bun scripts/compile.ts bun-linux-x64
  shasum -a 256 dist/vmbridge-linux-x64
)
```

### A. Google Cloud e2-micro controller

**Costs and eligibility checked December 13, 2026.** Start at [Google Cloud Free](https://cloud.google.com/free). Sign in, create or select a billing account, complete the verification requested for your country, and link a dedicated project. Card acceptance depends on the billing profile and issuer. Check the trial end date. To continue after a trial, verify your account is upgraded to paid billing and eligible for the ongoing Free Tier. Set a small monthly [budget alert](https://cloud.google.com/billing/docs/how-to/budgets) before provisioning. Alerts do not cap spend. Free Tier terms can change.

| Item | Use for this deployment |
|---|---|
| [Compute allowance](https://cloud.google.com/free/docs/free-cloud-features) | One month's worth of eligible non-Spot e2-micro hours per billing account, combined across eligible regions and projects. Check other usage first. |
| Eligible regions | Iowa us-central1, Oregon us-west1 or South Carolina us-east1. The example uses Iowa. |
| [Machine](https://cloud.google.com/compute/docs/general-purpose-machines) | Two shared virtual CPUs with a combined sustained allocation of 0.25 vCPU, burst capability and 1 GB RAM. |
| Disk | Up to 30 GB-months of standard persistent disk. Choose 30 GB pd-standard. A 40 GB disk exceeds the allowance. Balanced and SSD disks have different pricing. |
| [Network pricing](https://cloud.google.com/vpc/network-pricing) | Standard Network Tier lists the first 200 GiB of eligible internet egress per account per month across regions free. The Compute Engine Free Tier page separately lists 1 GB from North America with destination restrictions. Do not add these allowances or assume 200 GiB on the default Premium tier. |
| External IP | The example uses a Standard Tier ephemeral IPv4 address at USD 0.005/hour, about USD 3.65 for 730 hours. Google lists no address fee for external IPv6. Transfer charges can still apply. |

**Cost expectation** — Eligible compute and disk can cost $0. The IPv4 configuration below is a low-cost deployment. Other billable items may include extra storage, snapshots, overages, NAT and taxes. E2B credits do not pay Google Cloud charges. Keep normal browsing off this controller. No VPN exit node, public proxy or shared subscription link is required for T3 access.

#### Provision from your laptop

Install the [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) and authenticate with gcloud auth login. Create a fresh project in the console and link billing first. In a Bash shell replace the project ID. Use a principal authorized for VM creation, VPC administration, API enablement, SSH key management and [IAP TCP forwarding](https://cloud.google.com/iap/docs/using-tcp-forwarding). If your organization enforces OS Login, follow its SSH key policy. The example assumes a personal project using metadata-based SSH keys.

```bash
export PROJECT_ID='replace-with-your-project-id'
export REGION=us-central1 ZONE=us-central1-a VM=bridge-micro
(
  set -eu
  gcloud config set project "$PROJECT_ID"
  gcloud services enable compute.googleapis.com iap.googleapis.com
  gcloud compute networks create bridge-net --subnet-mode=custom
  gcloud compute networks subnets create bridge-subnet --network=bridge-net \
    --region="$REGION" --range=10.84.0.0/24
  gcloud compute firewall-rules create bridge-iap-bootstrap \
    --network=bridge-net --direction=INGRESS --action=ALLOW --rules=tcp:22 \
    --source-ranges=35.235.240.0/20 --target-tags=bridge-controller
  gcloud compute instances create "$VM" --zone="$ZONE" \
    --machine-type=e2-micro --provisioning-model=STANDARD \
    --image-family=debian-12 --image-project=debian-cloud \
    --boot-disk-size=30GB --boot-disk-type=pd-standard \
    --network-interface=subnet=bridge-subnet,network-tier=STANDARD \
    --tags=bridge-controller --no-service-account --no-scopes
)
gcloud compute instances describe "$VM" --zone="$ZONE" \
  --format='yaml(machineType,networkInterfaces,disks)'
gcloud compute ssh "$VM" --zone="$ZONE" --tunnel-through-iap
```

Check that the API reports e2-micro, a Standard access configuration and the intended disk type in the Disks console. The dedicated network avoids the default network's broad SSH rules. Keep the first IAP session open. Do not enable public SSH, HTTP or HTTPS. If provisioning fails, inspect existing resources before retrying. Avoid creating a second billable VM.

#### Establish private access

**Inside the VM**, record the login username and SSH host fingerprint. Install only runtime tools. Review the Tailscale installer before executing it. Enable MagicDNS and HTTPS certificates in your tailnet, restrict the VM to your own identity on TCP 22 and 443, and remove overlapping allow-all rules. The [tailnet policy example](#set-up-the-tailnet-before-changing-ssh) uses a tag. Assign that tag in the admin console if using that policy.

```bash
whoami
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
sudo apt-get update
sudo apt-get install -y curl ca-certificates less unattended-upgrades fail2ban python3-systemd
curl -fsSL https://tailscale.com/install.sh -o ~/install-tailscale.sh
less ~/install-tailscale.sh
sudo sh ~/install-tailscale.sh
sudo tailscale up --hostname=bridge-micro
tailscale ip -4
sudo adduser --disabled-password --gecos '' bridge
sudo chmod 700 /home/bridge
sudo install -d -m 700 -o bridge -g bridge /home/bridge/.vmbridge-private
```

**Laptop, second terminal** — connect Tailscale. Set ADMIN to the username just printed. Use the SSH key generated by gcloud or substitute your actual private key path. Verify the fingerprint before accepting. Confirm sudo works, then copy the cross-compiled executable from the build step. Compare the two SHA-256 results. Stop on a mismatch.

```bash
export ADMIN='replace-with-actual-username'
export KEY="$HOME/.ssh/google_compute_engine"
ssh -i "$KEY" -t "$ADMIN@bridge-micro" 'whoami; sudo -v'
cd "$HOME/vmbridge-private"
shasum -a 256 dist/vmbridge-linux-x64
scp -i "$KEY" dist/vmbridge-linux-x64 "$ADMIN@bridge-micro:vmbridge-linux-x64"
ssh -i "$KEY" "$ADMIN@bridge-micro" 'sha256sum ~/vmbridge-linux-x64'
```

When a fresh SSH session via Tailscale succeeds, delete only the temporary IAP rule from the laptop. Reopen it using the provisioning command if you need recovery. Keep your Google account recovery independent of your home network. Review effective firewall rules for the VM, including any organization policies. Verify that public inbound traffic is denied. Repeat the private login test and leave this new session open.

```bash
gcloud compute firewall-rules delete bridge-iap-bootstrap --project="$PROJECT_ID"
ssh -i "$KEY" "$ADMIN@bridge-micro"
```

**On the VM**, verify SSH uses keys only, disable password and root login if needed, and follow [automatic updates and intrusion guard](#automatic-updates-and-intrusion-guard) using Debian security origins. Do not copy the Ubuntu-specific AllowUsers line from the separate direct-host appendix. Use the actual username. The controller service below starts on boot independently of any laptop login.

```bash
sudo install -o root -g root -m 755 ~/vmbridge-linux-x64 /usr/local/bin/vmbridge-private
/usr/local/bin/vmbridge-private --help
sudo tee /etc/systemd/system/vmbridge-private.service >/dev/null <<'UNIT'
[Unit]
Description=VM Bridge private controller
After=network-online.target
Wants=network-online.target
[Service]
User=bridge
WorkingDirectory=/home/bridge
Environment=HOME=/home/bridge
Environment=VMBRIDGE_HOME=/home/bridge/.vmbridge-private
ExecStart=/usr/local/bin/vmbridge-private run --host 127.0.0.1 --port 3774
Restart=on-failure
RestartSec=5
UMask=0077
NoNewPrivileges=yes
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now vmbridge-private
sudo systemctl status vmbridge-private --no-pager
sudo tailscale serve status
sudo tailscale serve --bg http://127.0.0.1:3774
sudo tailscale serve status
```

Use the private setup link in the service journal via a local SSH forward if necessary. Keep that link secret. Set the dashboard password and configure the advertised HTTPS address using the full Serve hostname. Verify the pairing link references that hostname, never localhost. Pair via Tailscale on the iPhone. Test after a VPS reboot. Keep the bridge state directory backed up separately. Do not enable Funnel or publish port 3774.

#### Validate 1 GB operation and billing

While the phone streams an agent response and again after sandbox wake, check `free -h`, `sudo systemctl show vmbridge-private -p MemoryCurrent -p NRestarts` and `sudo journalctl -k -b | grep -Ei 'out of memory|killed process'`. Repeat with your expected simultaneous threads. If the service is killed or unresponsive, reduce concurrency or change the controller host. Do not assume that increasing the E2B worker size will fix controller memory pressure. Check Google Cloud Billing by SKU after usage appears. Delete unused VMs and verify detached disks and reserved addresses when retiring the pilot.

#### Optional IPv6-only experiment

Google supports [IPv6-only networking](https://cloud.google.com/compute/docs/ip-addresses/configure-ipv6-address) on supported Debian and Ubuntu configurations. A free IPv6 address does not provide connectivity to IPv4-only services. The provisioning commands above are IPv4-specific. Do not remove the only working management path to try IPv6.

For a separate validation, use a custom VPC subnet with external IPv6 and a supported image. Select IPv6-only with no external IPv4. Check applicable network tier charges, configure a recovery method first and deny unsolicited IPv6 ingress. The IPv4 IAP rule above cannot bootstrap this configuration. Use a supported console or startup-script bootstrap with secure credential delivery. Test package updates, Tailscale login, DNS, the E2B API, actual preview hosts and WebSocket reconnects, GitHub and required OAuth endpoints. Test the entire phone-only wake cycle. If any required service lacks a working IPv6 path, retain IPv4 or use option B. NAT or a proxy can introduce costs. This path has not been validated.

### B. Alternative Cloudflare Workers controller

Skip this section if you deployed the recommended VPS. This option replaces the controller and its Tailscale entry point.

```mermaid
flowchart TD
  Client["T3 mobile or desktop"] -->|Authenticated HTTPS| Worker["VM Bridge on Cloudflare Workers"]
  Worker --> State["Durable Object with SQLite and alarms"]
  State -->|Manage and connect| Box["On-demand E2B sandbox"]
```

The [official deployment guide](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/docs/cloudflare.md) describes the Worker, SQLite-backed Durable Object and persistent alarms. The Durable Object handles VM lifecycle jobs even after the phone disconnects. The [Workers socket implementation](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/workers/socket.ts#L6-L16) forwards headers during WebSocket upgrade. This is source verification only.

1. Use a fresh Worker name in wrangler.jsonc, keeping the existing BridgeObject binding and migration. Confirm your Cloudflare account and review the repository and patch before publishing. Save a unique random dashboard password and a separate random encryption key in 1Password. Use at least 32 random characters for each. Never put them in source control. Keep the encryption key for the life of this deployment.
2. In a trusted terminal, deploy the patched checkout. These commands create cloud resources when executed. The project pins Wrangler in its deploy script. The Worker refuses normal setup until both secrets are present. Enter secret values at the interactive prompts only.

```bash
cd "$HOME/vmbridge-private"
bunx wrangler@4.166.0 login
bunx wrangler@4.166.0 whoami
bun run deploy
bunx wrangler@4.166.0 secret put VMBRIDGE_PASSWORD
bunx wrangler@4.166.0 secret put VMBRIDGE_ENCRYPTION_KEY
```

3. Visit the resulting HTTPS workers.dev address and authenticate. Monitor Workers and Durable Object quotas. The project's single-client test fits the free plan, but account quotas are shared. Use independent monitoring and review limits before relying on it. Preserve the Worker name, storage and encryption key across upgrades. Recheck the private-preview patch before every deploy. Avoid placing a browser-only login challenge in front of T3 without verifying native pairing and WebSockets.

### Configure the chosen controller



1. In the VM Bridge dashboard add **E2B** under provider accounts, supply the project key and select Medium for the pilot. Keep other backends disabled so you can verify where the worker runs. Set a small pilot budget, for example $5, and verify the alert behavior. The project documents an 80% warning. Do not rely on a warning as a hard stop.
2. Connect GitHub with access limited to a disposable repository containing only a README and an initial commit. If the integration requires broader permissions, use a separate test account. Review any shared environment variables, skills and instructions before starting the worker.

### 2. Pair T3 and validate every agent

1. On the iPhone install the [T3 mobile app](https://t3.codes/docs/remote-access). For A, connect Tailscale first. Open your cloud controller dashboard, create a fresh pairing link under **Devices**, and add it as a remote environment in T3. Keep the link private. Pair the laptop separately. Confirm the phone shows the remote repository with Wi-Fi disabled.

2. Create a fresh E2B worker for the disposable repository. Do not reuse a pre-patch sandbox. Check the worker ID and the returned network policy through E2B sandbox details or its API. Require an explicit false value for allowPublicTraffic. Keep secrets out of logs.
3. Before adding sensitive credentials, check a harmless test app on your own sandbox with no app-level authentication. A direct anonymous preview request must be rejected by E2B, while the same app through the authorized VM Bridge relay should work. An application login screen alone cannot prove edge protection. Check T3 streaming, OpenCode and the relay again after wake and controller restart. Stop if policy is missing, a direct anonymous request reaches the app, or authorized traffic fails. Never fall back automatically to public previews.
4. Use VM Bridge’s agent sign-ins for supported accounts. Check the following four paths independently. The [gateway code](https://github.com/vkpdeveloper/vmbridge/blob/c57fdeb32c252d0841caae4b7812d99dd192bc86/apps/server/src/gateway/agents.ts#L5-L58) disables installation and authentication through the paired T3 client. The direct-host setup later in this guide applies to a T3 environment you administer directly.

| Tool | Setup and verification |
|---|---|
| Claude Code | Configure the Claude sign-in in VM Bridge. Confirm a Claude model can start a thread on the worker. |
| Codex | Configure the OpenAI sign-in in VM Bridge. Verify the intended account and run a separate Codex thread. |
| OpenCode + Z.ai | Select Z.AI Coding Plan or Z.AI as described in [Z.ai setup](#zai-through-opencode). If the dashboard lacks that login, use a trusted interactive worker terminal under the actual OpenCode identity and configuration with opencode auth login. Check the GLM model list, submit a small request and confirm Z.ai usage. Other OpenCode models remain selectable. Do not assume the Mac’s auth cache is present in E2B. |
| Antigravity | Check whether the worker reports a ready Antigravity instance. The reviewed bridge has no dedicated Antigravity sign-in mapping. If missing, use a separate cloud T3 environment following the direct VPS section below. Pair it to the phone and use a separate clone with a private Git remote. A separate host cannot read uncommitted E2B files. |

5. Create a separate checkout for each active thread using the worktree procedure below, substituting the real worker paths. Use a separate branch for the cloud fallback. Give each agent this test, substituting its own tool name.

> Report pwd, git status --short --branch and git rev-parse --short HEAD. Confirm this is the assigned disposable checkout. Create only an untracked file named vmbridge-pilot-TOOL.txt containing resume-test. Show git status again. Do not commit, push, install dependencies, print environment variables or run a web server.

6. Record the environment, branch and model used by each agent. Confirm each marker is visible only in its own checkout. Test in parallel once individual logins succeed. Move to Large for overlapping builds if Medium runs low on memory. If all four tools must run inside E2B, a separate cloud environment is a partial result. Require a working Antigravity thread in the sandbox before declaring that deployment complete.

### 3. Verify persistence, then shut down

- Record the sandbox ID, branch and HEAD. Let VM Bridge pause the idle worker. Confirm paused state in E2B. The provider matrix describes a 60-minute fallback after start or wake, extended during active work. Do not confuse that fallback with your configured idle timer.
- Send a follow-up in the same thread asking it to read its own marker file and report the branch and HEAD. Confirm the marker survived and no second worker was created. If it fails, do not rely on pause for important work.
- Export any useful changes to a reviewed branch or independent backup before deletion. A pause retains sensitive state. The VPS backup below cannot see E2B files.
- Only after the outage drill below, release the disposable worker through VM Bridge and verify in E2B that no running or paused sandbox or unwanted snapshot remains. Check Usage again. For a discarded pilot, revoke credentials and pairings after exporting work. Keep the cloud controller available for normal use.

### 4. Prove the home-outage workflow

1. While online, finish phone pairing, authenticate the agents and verify that each required project is hosted remotely. Use a disposable branch. Run this test **before** deleting the test worker.
2. Shut down the Mac and disable Wi-Fi on the phone. For A enable Tailscale without a home exit node. Open the controller over cellular and confirm the sandbox is paused.
3. From T3 on the iPhone send a new message asking for the existing marker, branch and HEAD. Verify the same worker resumes, output streams and an approval can be answered. Create a harmless change and confirm its diff.
4. Close the client, allow the worker to pause and reopen it from cellular. Verify continuity, Git access and another wake. Confirm the application preview works if required. Repeat separately for any independent Antigravity host.
5. If the dashboard fails, check mobile service, DNS, Tailscale on A or Worker quotas on B. If only T3 fails, check the pairing hostname and WebSocket connection. If T3 connects but tasks fail, check E2B credit expiry, worker state, provider credentials and any dependency still using your home network.

---

## Alternative deployment · Private coding VPS with T3 Code

This appendix runs the coding tools directly on a larger server. Skip it for the e2-micro controller except for explicitly linked reference sections.

Run Claude Code, Google Antigravity, OpenAI Codex and OpenCode with Z.ai GLM models on one Ubuntu server. Start work from a laptop, check a diff on a phone, and resume on another device without copying a checkout. Each active task gets its own Git branch and directory.

**Ubuntu reference build · 13 December 2026** — Ubuntu Server 24.04 LTS, x86-64, systemd, one human operator, trusted repositories, hosted models. This is a deployment guide. The commands have not been run against a live VPS. Links point to vendor documentation that can change independently of this guide.

**Direct VPS starting point** — 2 vCPU, 4 GiB RAM and 60 GB SSD. Run one coding task at a time initially. Keep SSH and T3 private over Tailscale. Add Cloudflare Tunnel only for a web application that needs a hostname outside the tailnet. Use OpenCode as the client for Z.ai.

[VM Bridge option](#optional-vm-bridge-workers) · [Cloudflare Tunnel](#cloudflare-tunnel-for-web-apps) · [Z.ai setup](#zai-through-opencode)

## Choose the access policy first

| Path | What to enable | Who can reach T3 |
|---|---|---|
| A · Private default | Tailscale, OpenSSH and Tailscale Serve | Authorized tailnet devices over HTTPS, paired to T3 |
| B · Optional remote access | T3 Connect in addition to A | Authorized clients through T3’s hosted route, including devices outside the tailnet |
| C · Optional Grok Bot | B plus a compatible remote MCP client with OAuth | An approved outside agent within its T3 grant |

All three can keep inbound public VPS ports closed. B and C add an internet-accessible, authenticated service route. **For a strict tailnet-only policy, stop at A.** Outbound access still sends selected code and prompts to model providers. Hosting the tools yourself does not make inference private.

```mermaid
flowchart TD
  D["Laptop or phone"] -->|Tailnet HTTPS| S["Tailscale Serve"]
  D -->|Optional| C["T3 Connect"]
  G["Grok Bot if compatible"] -->|OAuth MCP| C
  S --> T["T3 Code on 127.0.0.1:3773"]
  C --> T
  T --> A["Claude Code"]
  T --> B["Antigravity"]
  T --> X["Codex"]
  T --> O["OpenCode"]
  A --> W["Separate worktrees on one disk"]
  B --> W
  X --> W
  O --> W
  O -->|Outbound API| Z["Z.ai GLM"]
  W -->|Hourly Borg| R["Encrypted off-site storage"]
```

[Install and secure the host](#1-secure-the-host) · [T3](#2-run-t3-as-a-user-service) · [Access](#3-pair-your-devices) · [Vault](#4-manage-credentials) · [Providers](#5-enable-the-four-providers) · [Git](#6-run-four-tasks-in-parallel) · [Grok](#7-connect-grok-bot-conditionally) · [Recovery](#8-back-up-and-restore) · [Checks](#9-acceptance-and-maintenance)

## 1. Secure the host

### Provisioning

Hosted models run remotely. The VPS pays the memory cost of local agent processes, language servers, test runners, databases and browser sessions. Installing four clients does not require running all four simultaneously. These are planning estimates, not measured minimums.

| Workload | Starting size | How to use it |
|---|---|---|
| Small projects, occasional edits | 2 vCPU / 4 GiB / 60 GB | One active thread, stagger tests and backups |
| Daily development with overlapping tasks | 4 vCPU / 8 GiB / 80 GB | Try two active threads, measure before adding more |
| Multiple builds or browser tests | 4–8 vCPU / 16 GiB or more | Size from actual peak usage or move builds to CI |

No GPU is required for hosted inference. Start with a resizable VM. Run a representative build and test suite while one thread is active, then repeat with two. Use the following on the VPS.

```bash
free -h
df -h /home
vmstat 2 15
ps -eo pid,comm,rss --sort=-rss | head -15
sudo journalctl -k -b | grep -Ei 'out of memory|killed process' || true
```

Watch available memory, repeated swap activity (si/so), sustained CPU saturation and out-of-memory kills. Reduce concurrent tasks or increase RAM if memory pressure persists. If CPU is saturated with memory to spare, increase cores or move builds to CI. Budget separately for APIs, subscriptions, disk, backups and any worker runtime.

### Optional VM Bridge workers

[VM Bridge](https://github.com/vkpdeveloper/vmbridge) is an alternative to keeping every checkout on the VPS. It manages remote machines, packs repositories onto available workers and wakes idle workers on demand. Keep the controller available on an always-on machine. For the E2B deployment use controller A or B above. A sleeping laptop cannot serve as an always-available controller.

| Decision | Direct VPS | VM Bridge |
|---|---|---|
| Checkout location | VPS disk | Worker disk or provider checkpoint |
| Good fit | Frequent edits, predictable monthly cost | Bursty workloads or separate project environments |
| Access | Tailnet to T3 | Tailnet to controller plus a separate controller-to-worker route |
| Recovery | Section 8 covers local worktrees | Protect each worker separately and back up controller state |
| Cost | VPS and storage | Controller, active workers, retained disks, snapshots and traffic |

Check the [provider matrix](https://github.com/vkpdeveloper/vmbridge/blob/main/docs/PROVIDERS.md) before selecting a backend. Hetzner is absent from the reviewed list. A Hetzner machine can host the controller, but [powered-off Hetzner servers remain billable](https://docs.hetzner.com/cloud/billing/faq/). Sleep savings depend on the worker provider. Do not assume one VM per repository or guaranteed isolation.

**Pilot after sections 1 and 3A** — keep existing local repositories intact. If using only the controller, skip section 2 and the T3 Serve mapping in 3A. Use the SSH forward below. Create a dedicated account with no sudo or access to coder’s files.

```bash
sudo adduser --disabled-password --gecos '' bridge
sudo chmod 700 /home/bridge
sudo loginctl enable-linger bridge
sudo -iu bridge
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export PATH="$HOME/.local/bin:$PATH"
umask 077
curl -fsSL https://raw.githubusercontent.com/vkpdeveloper/vmbridge/main/install.sh -o ~/install-bridge.sh
less ~/install-bridge.sh
sh ~/install-bridge.sh
vmbridge run --host 127.0.0.1 --port 3774
```

1. On the laptop run `ssh -N -L 127.0.0.1:3774:127.0.0.1:3774 agent-vps`. Open the printed setup link locally through this forward. Set a unique dashboard password before pairing. Keep the setup token private.
2. Start with a private-preview backend such as Daytona medium (2 vCPU / 4 GB in the reviewed matrix). Limit the provider credential to a dedicated project and set a spending alert. Confirm anonymous requests cannot reach worker services. Avoid public-preview backends for this policy. A private controller does not make a public worker private. Check T3, OpenCode (4096) and the preview relay (4797). Provider-mediated private previews still depend on provider authentication. For strictly tailnet-only service paths, stay with the direct VPS.
3. Connect a disposable repository and sign in only the agents needed. In Settings → Devices create a pairing link and add it as a remote environment in T3 Code. A localhost link works only through the active forward. For phone use, configure the controller’s documented Tailscale address in [VM Bridge settings](https://vmbridge.ordinity.com/docs), use a distinct authorized HTTPS route and generate a new pairing link. Verify that its hostname resolves from the phone. Keep the SSH forward as a fallback. Never replace the T3 route on 443 accidentally.
4. For the standalone OpenCode path, install the CLI on the trusted client, authenticate to the controller with its pairing flow, and run `vb opencode` inside a test Git repository. Use `vb opencode resume` to reconnect. Verify Z.ai authentication on the actual worker. Do not distribute a master vault token as a shared environment variable. Confirm Antigravity and each other required runtime on a worker before migrating.
5. Stop the foreground controller with Ctrl+C. As bridge run `vmbridge service install --host 127.0.0.1 --port 3774`. Check `ss -lnt | grep :3774`, restart the host and repeat the pairing test. Verify both a committed and an uncommitted test file after idle sleep and wake. Check actual billing. Keep an independent copy before releasing a worker.
6. Protect ~/.vmbridge as sensitive data. The default local backup below omits it and all remote worker disks. If the pilot fails, export work, revoke pairings and provider keys, release test resources in the provider console and run `vmbridge service uninstall`. Confirm billing has stopped.

### Provision the direct VPS

Choose a provider with a tested rescue console, a stateful firewall covering IPv4 and IPv6, and a region close to your devices. Create a fresh VM with the provider’s Ubuntu image and a named administrator with sudo. Examples use **ubuntu**. Replace it everywhere if your account differs. Enable MFA at the provider and on the identity accounts. Never give a coding agent cloud administrator credentials.

Run each block in Bash as the user named above it. Stop on errors. Replace example names, domains, addresses and backup paths before use. This assumes a fresh host. Inspect existing configuration before reusing any block on another machine.

**Laptop** — generate a dedicated passphrase-protected key or use a hardware-backed key. Give the provider only the public half during provisioning.

```bash
ssh-keygen -t ed25519 -a 64 -f ~/.ssh/agent-vps -C agent-vps-admin
cat ~/.ssh/agent-vps.pub
```

Use the provider console for bootstrap with all unsolicited inbound traffic denied. If initial SSH is necessary, temporarily permit TCP 22 only from your current address. Verify the host key fingerprint against the console. Keep the console and original session open through the second login test.

**Administrator on VPS**

```bash
sudo apt update
sudo apt upgrade -y
sudo apt install -y openssh-server git curl ca-certificates less jq tmux ufw \
  fail2ban python3-systemd unattended-upgrades borgbackup openssl
sudo adduser --disabled-password --gecos '' coder
sudo chmod 700 /home/coder
sudo loginctl enable-linger coder
id coder
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

Keep coder out of sudo, docker, lxd and other privileged groups. Only the administrator can log in over SSH. The T3 service and its children run as coder. The backup job runs separately as root with a restricted filesystem view. All four providers share one Unix identity and can potentially read each other’s tokens. For mutually untrusted projects, use separate VMs or separate service users with independent T3 instances, credentials and clones. Worktrees alone cannot enforce access boundaries.

### Set up the tailnet before changing SSH

Install Tailscale on the laptop and phone. In the admin console enable MagicDNS and HTTPS certificates. Use a generic hostname because certificate transparency logs can reveal it. Restrict access using the [Tailscale policy editor](https://tailscale.com/kb/1337/policy-syntax). Example for a dedicated tailnet, using your actual sign-in address and a tag assigned to this VPS only:

```json
{
  "tagOwners": {"tag:devbox": ["autogroup:admin"]},
  "grants": [
    {"src": ["you@example.com"], "dst": ["tag:devbox"], "ip": ["tcp:22", "tcp:443"]}
  ]
}
```

Review overlapping grants and legacy ACLs. A broad allow rule still grants access. Preserve unrelated rules on shared networks. Test that another identity cannot reach the host. For web-only users, grant only tcp:443 and separately manage their T3 permissions.

**Administrator** — review the installer before running it. Alternatively use the [signed Ubuntu package instructions](https://tailscale.com/download/linux/ubuntu-2404).

```bash
curl -fsSL https://tailscale.com/install.sh -o ~/install-tailscale.sh
less ~/install-tailscale.sh
sudo sh ~/install-tailscale.sh
sudo tailscale up --hostname=agent-vps --advertise-tags=tag:devbox
tailscale status
tailscale ip -4
```

Complete the printed login and approve the tag. Use standard OpenSSH over Tailscale here. On the laptop, append this stanza to ~/.ssh/config, adjusting the host to the tailnet IP if MagicDNS is unavailable.

```sshconfig
Host agent-vps
    HostName agent-vps
    User ubuntu
    IdentityFile ~/.ssh/agent-vps
    IdentitiesOnly yes
    ForwardAgent no
```

**Laptop** — verify the fingerprint, then verify sudo. Do not proceed until this works.

```bash
ssh -t agent-vps 'whoami; sudo -v; echo "$SSH_CONNECTION"'
```

**Administrator** — confirm the connection uses tailnet addresses. Check that UFW manages IPv6 and that the default SSH configuration includes sshd_config.d. Review any existing rules before enabling.

```bash
grep '^IPV6=yes' /etc/default/ufw
sudo ufw status verbose
sudo tee /etc/ssh/sshd_config.d/00-agent-vps.conf >/dev/null <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
AllowUsers ubuntu
AllowAgentForwarding no
X11Forwarding no
EOF
sudo sshd -t && sudo systemctl reload ssh
sudo sshd -T | grep -E '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|authenticationmethods|allowusers) '
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow in on tailscale0 to any port 22 proto tcp
sudo ufw allow in on tailscale0 to any port 443 proto tcp
sudo ufw enable
sudo ufw status numbered
```

Repeat the laptop test in a fresh connection. Remove any public SSH allowance at the provider and in UFW. Deny unsolicited public inbound traffic for both address families. Tailscale can use outbound relays when direct connections fail. Tailscale manages its own firewall chains, so enforce tailnet permissions in its policy too. Avoid Docker-published ports. A listener on all interfaces can still be blocked by a firewall, so verify both configuration and actual reachability.

**Lockout recovery** — from the provider console, inspect tailscaled and the policy, correct AllowUsers or move the new SSH drop-in outside sshd_config.d, run sudo sshd -t and reload ssh. Keep the provider firewall closed. Restore key-only access before continuing.

### Hetzner firewall cutover

Once a second SSH connection works over Tailscale, create a [Hetzner Cloud Firewall](https://docs.hetzner.com/cloud/firewalls/faq/) with **zero inbound rules**. Explicitly remove any suggested SSH or ICMP rules. Leave outbound rules empty for unrestricted egress. Attach it to the correct server and verify its applied state. Remove overlapping inbound allows on other attached firewalls. An unattached firewall changes nothing. Review private-network reachability separately.

This stateful policy blocks unsolicited public inbound traffic and admits replies to outbound connections. Tailscale may relay traffic over DERP when direct UDP connectivity is unavailable. Run `tailscale ping agent-vps` from a trusted device. Keep the rescue console available while verifying a fresh login. From a device outside the tailnet, test your own public IPv4 and IPv6 on TCP 22, 80, 443, 3000, 3773 and 3774. No service should answer directly. Repeat after reboot. Do not remove the tailnet interface rules from UFW.

### Cloudflare Tunnel for web apps

**Skip this section for a coding-only VPS.** The private administration path works independently. For public production traffic, prefer a separate application host with no developer credentials. If sharing the VPS, run the app under a dedicated unprivileged account and deploy a reviewed build outside coder’s home. Local accounts can still reach loopback listeners. Keep application authentication enabled.

```mermaid
flowchart TD
  U["Web visitor"] --> E["Cloudflare edge and WAF"]
  E --> P["Access policy for private apps"]
  P --> T["Cloudflare Tunnel"]
  E -->|Public site only| T
  H["cloudflared on app host"] -->|Outbound connection| T
  H --> A["App on 127.0.0.1:3000"]
```

1. Put the domain on Cloudflare and confirm its zone is active. Run the app on 127.0.0.1:3000. Check `curl -I http://127.0.0.1:3000` and `ss -lnt`. Replace 3000 with the real app port. Never publish T3, SSH, VM Bridge, a database, a debug console or a wildcard route.
2. For a team preview, first create a [self-hosted Access application](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/) for preview.example.com. Allow only named identities, enforce MFA at the identity provider and test with an unauthorized account. For an intentionally public site, use a separate hostname and keep administrative endpoints private.
3. Under Cloudflare Zero Trust create a remotely managed Cloudflared tunnel. Install cloudflared from [Cloudflare’s signed package repository](https://pkg.cloudflare.com/). Select the Ubuntu instructions and verify `cloudflared --version` and `command -v cloudflared`. Allow [outbound TCP and UDP 7844](https://developers.cloudflare.com/tunnel/configuration/) plus DNS and normal HTTPS. No inbound 80 or 443 rule is needed.
4. Save only the tunnel token from the dashboard in the root-owned environment file below as a single line `TUNNEL_TOKEN=VALUE`. Use sudoedit to keep it out of shell history. Verify the binary path matches ExecStart. Use one service installation method per host.

```bash
sudo install -d -m 700 /etc/agent-tunnel
sudo install -m 600 /dev/null /etc/agent-tunnel/token.env
sudoedit /etc/agent-tunnel/token.env
sudo tee /etc/systemd/system/agent-tunnel.service >/dev/null <<'EOF'
[Unit]
Description=Cloudflare web application tunnel
After=network-online.target
Wants=network-online.target
[Service]
DynamicUser=yes
EnvironmentFile=/etc/agent-tunnel/token.env
ExecStart=/usr/bin/cloudflared tunnel --no-autoupdate run
Restart=on-failure
RestartSec=5
NoNewPrivileges=yes
ProtectHome=yes
ProtectSystem=strict
PrivateTmp=yes
[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now agent-tunnel
sudo systemctl status agent-tunnel --no-pager
```

5. Confirm Healthy in Cloudflare. Add exactly one published application route from preview.example.com to HTTP service 127.0.0.1:3000. Verify the proxied DNS record points to the tunnel. Remove obsolete direct origin records after checking dependencies. Update cloudflared via the package manager.
6. Test from cellular with Tailscale off. The preview should require Access sign-in, the public hostname should serve only the intended app, and direct origin connections should fail. During a maintenance test stop agent-tunnel and verify uncached origin requests fail while Tailscale SSH remains available. Restart it immediately. To roll back, remove the hostname route, disable the service and revoke the tunnel token.
7. Verify the [Free Managed Ruleset](https://developers.cloudflare.com/waf/get-started/) in Security settings and review Security Events. Free zones receive a limited managed ruleset by default. Coverage of any specific vulnerability is not guaranteed. Patch applications, enforce authorization, limit uploads and keep uploaded content outside executable paths. Tunnel, WAF and SSH keys cannot prevent compromised dependencies, stolen credentials, unsafe agent permissions or malicious outbound traffic.

### Automatic updates and intrusion guard

**Administrator**

```bash
sudo tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
sudo systemctl enable --now apt-daily.timer apt-daily-upgrade.timer
sudo unattended-upgrade --dry-run --debug
sudo tee /etc/fail2ban/jail.d/agent-vps.local >/dev/null <<'EOF'
[sshd]
enabled = true
backend = systemd
maxretry = 5
findtime = 10m
bantime = 30m
EOF
sudo fail2ban-client -t && sudo systemctl enable --now fail2ban
sudo systemctl restart fail2ban
sudo fail2ban-client status sshd
```

Verify Ubuntu security origins in the dry run. Fail2ban watches SSH failures only. Check enforcement from a spare authorized device with console recovery available because firewall chain order varies. Recover an accidental ban with sudo fail2ban-client set sshd unbanip ADDRESS. Schedule reboots when /var/run/reboot-required exists. Third-party tools require their own updates.

## 2. Run T3 as a user service

**Administrator** — open a coder login shell. Repeat these two lines whenever the guide switches back to coder. Use exit to return to the administrator.

```bash
sudo -iu coder
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
```

**coder** — check that the lingering user manager is reachable. Use the stable standalone CLI. Review the installer and record the installed version. For a repeat build, set T3CODE_VERSION to the exact tested release before running the installer.

```bash
umask 077
systemctl --user list-units --type=service
mkdir -p ~/.local/bin ~/.t3 ~/repos ~/.worktrees
export PATH="$HOME/.local/bin:$PATH"
curl -fsSL https://t3.codes/install.sh -o ~/install-t3.sh
less ~/install-t3.sh
sh ~/install-t3.sh
t3 --version
cat > ~/.t3/service.env <<'EOF'
T3CODE_HOST=127.0.0.1
T3CODE_PORT=3773
EOF
chmod 600 ~/.t3/service.env
t3 service install
t3 service status
t3 status
ss -lnt | grep ':3773'
curl -sS -o /dev/null -w '%{http_code}\\n' http://127.0.0.1:3773/
```

Expect a loopback listener and an HTTP response. Stop if the service listens on a wildcard address. If the user bus is missing, check loginctl show-user coder -p Linger and the user manager service from the administrator account. Never start a competing foreground server on the same port. Pairing codes and sign-in links are credentials. Keep them out of logs and chat.

## 3. Pair your devices

### A. Tailscale HTTPS

**Administrator** — use [Tailscale Serve](https://tailscale.com/kb/1312/serve) as a persistent private reverse proxy. This keeps Tailscale administration away from coder. Check for an existing 443 route first.

```bash
sudo tailscale serve status
sudo tailscale serve --bg http://127.0.0.1:3773
sudo tailscale serve status
```

1. On the laptop with Tailscale connected, open the exact HTTPS address printed by Serve. Use the full ts.net hostname for certificate validation.
2. As coder run `t3 auth pairing create`. Enter the fresh code at the pairing prompt. If given a loopback link, use the code at the HTTPS origin instead of opening localhost on the phone.
3. Repeat with a new code on the phone. Bookmark the private URL. Check that both clients show the same environment and thread. Revoke a test client under **Settings → Sharing & access** and verify it loses access.
4. On cellular with Tailscale disabled, the private hostname must be unreachable. Reconnect before continuing. Never enable Funnel. Remove this specific Serve route with `sudo tailscale serve --https=443 --set-path=/ off`.

If HTTPS setup is pending, use `ssh -N -L 127.0.0.1:3773:127.0.0.1:3773 agent-vps` on the laptop and visit http://127.0.0.1:3773 there. Close the tunnel with Ctrl+C. The paired HTTPS and localhost origins can require separate authentication.

### B. T3 Connect

As coder run `t3 connect`, open the printed sign-in link yourself and verify the account and environment. Run `t3 status` and recheck the loopback listener. Leave LAN mode disabled. On your other device sign in with the same account in the T3 app or [hosted web client](https://app.t3.codes). Verify the same test thread over cellular with Tailscale off. If you require A only, switch off T3 Connect in Sharing & access, revoke outside grants and retest. Signing out of one client does not stop the VPS service.

## 4. Manage credentials

Create a private custom 1Password vault named **Agent-VPS**. Grant access only to your trusted devices and identities. Keep infrastructure recovery material in a separate operator vault that coder cannot access.

| Item | Where it belongs | Runtime handling |
|---|---|---|
| Admin SSH private key | Operator device or 1Password SSH agent | Only public key on VPS, no forwarding |
| Git deploy key | Dedicated repository identity | Read-only by default, rotate separately |
| Model API keys | Agent-VPS, one per project/provider | Limit spend and scope, revoke independently |
| OAuth sessions | Provider-managed files in coder’s home | Authenticate on VPS, reauthorize after rebuild |
| Borg passphrase, exported key and backup SSH key | Operator recovery vault | Root-only files on VPS, independent recovery copy |

Install [1Password CLI](https://developer.1password.com/docs/cli/get-started/) on trusted laptops and enable desktop integration. For a concrete test, create an API Credential item named Sandbox with a credential field. **Laptop** — this checks that a value resolves without displaying it.

```bash
op whoami
SANDBOX_KEY='op://Agent-VPS/Sandbox/credential' \
  op run -- sh -c 'test -n "$SANDBOX_KEY" && echo "Credential resolved"'
```

For a noninteractive VPS job, install the CLI using the vendor’s Linux instructions. Create a read-only [service account](https://developer.1password.com/docs/service-accounts/) limited to a separate vault containing just the job’s secrets. As administrator, store its token using sudoedit in a root-owned mode 0600 file outside the repo. In a dedicated systemd unit use LoadCredential=op-token:/etc/agent-secrets/op-token and run a root-owned wrapper under the job’s own unprivileged user. Example wrapper body:

```bash
#!/bin/bash
set -eu
export OP_SERVICE_ACCOUNT_TOKEN="$(cat "$CREDENTIALS_DIRECTORY/op-token")"
export SANDBOX_KEY='op://Agent-Jobs/Sandbox/credential'
exec op run -- env -u OP_SERVICE_ACCOUNT_TOKEN /usr/local/bin/trusted-job
```

Replace trusted-job with your reviewed executable. Keep the job user separate from coder. For the four interactive providers below, use their native login flows. A laptop’s op run environment does not propagate into an existing T3 service. Never put the vault token into T3’s environment. Processes can read secrets supplied to them, and OAuth caches may contain plaintext credentials. Do not sync entire home directories, browser profiles or session cookies.

## 5. Enable the four providers

Select the **VPS environment** in the T3 web interface. Install each provider on that machine. Check the account and billing source before the first paid request. Start in Supervised mode and review shell, filesystem and network requests individually. Do not enable blanket approvals.

| Provider | Setup under Settings → Providers | Readiness check |
|---|---|---|
| [Claude Code](https://t3.codes/docs/providers-claude) | Choose Set up. Allow T3 to install Claude Code. Open Anthropic’s sign-in link on your laptop and return the requested code to T3. | Confirm the intended Claude account and select a listed model. If needed, run `claude auth login` as coder. |
| [Antigravity](https://t3.codes/docs/providers-antigravity) | Enable Antigravity. Install its managed Google runtime if prompted. Keep at least 1.25 GiB free for installation. Select Sign in and finish the Google flow. | Wait for the model list. An existing IDE login may be separate. Check Google account eligibility if access fails. |
| [Codex](https://t3.codes/docs/providers-codex) | Add provider → Codex → Sign in to Codex. Allow installation and use the device code on your laptop. Enable device sign-in in ChatGPT security settings if prompted. | Confirm the VPS provider is ready. Verify the selected subscription or API billing account. |
| [OpenCode](https://t3.codes/docs/providers-opencode) | Install and authenticate OpenCode 2 below, then enable OpenCode. Leave Server URL empty for T3’s managed local server. | Refresh provider status and select an authenticated model. Confirm no external OpenCode port was opened. |

### OpenCode 2

**coder** — use the [OpenCode installer](https://opencode.ai/) or the alternative npm command below, once. T3 documents support for 2.0.18 and newer in the 2.x line. On a machine with OpenCode 1, stop and back up its data first. Version 2 migrates the shared database. Avoid mixing both installations.

```bash
curl -fsSL https://opencode.ai/v2/install -o ~/install-opencode.sh
less ~/install-opencode.sh
bash ~/install-opencode.sh
export PATH="$HOME/.opencode/bin:$HOME/.local/bin:$PATH"
command -v opencode
opencode --version
opencode auth login
```

### Z.ai through OpenCode

At the login prompt above, use the [Z.ai OpenCode instructions](https://docs.z.ai/devpack/tool/opencode). Z.ai supplies GLM models through OpenCode, so it uses the existing OpenCode worktree and does not require another server process.

| Account | OpenCode login choice | Billing check |
|---|---|---|
| GLM Coding Plan | Z.AI Coding Plan | Use the key from your individual or team plan. Check the plan quota. |
| Standard API | Z.AI | Use the regular API key. Verify API balance and spending limits. |

1. Store the key in Agent-VPS under a separate item for the selected plan. Paste it only into the interactive authentication prompt on the VPS as coder. Do not embed it in a repository, command line, service.env or conversation. OpenCode may retain credentials locally.
2. Run `opencode` in the chosen checkout, enter `/models` and select a GLM model listed for your account. The [Coding Plan catalog](https://models.opencode.ai/providers/zai-coding-plan/) uses the provider ID zai-coding-plan. Avoid hardcoding a model ID that may have changed.
3. In T3 refresh the VPS provider status, open an OpenCode thread and select the same Z.ai model. Ask for a one-line reply without file changes. Verify the corresponding usage in Z.ai before assigning real work. If the plan is exhausted, stop or choose another provider explicitly. Avoid silent fallback to paid API credits.
4. For a missing model, verify the runtime user, plan selection and installed OpenCode version. Repeat the login on the worker if using VM Bridge. Refresh the provider after rotating a key. Revoke the old key in Z.ai. Disable public conversation sharing for sensitive projects.

### OpenCode troubleshooting

 If using an existing supported Node/npm installation instead of the installer, run `npm install --global --prefix "$HOME/.local" @opencode/cli` and repeat the version and auth checks.

If T3 cannot find OpenCode, get its absolute path with `command -v opencode`, set the executable path in provider configuration if available, or add the executable directory to the user service’s PATH via a systemd user override. Identify the unit using `systemctl --user list-unit-files | grep -i t3`. Run `systemctl --user edit UNIT_NAME` and enter the following, adapting paths to the installed binary.

```ini
[Service]
Environment="PATH=/home/coder/.opencode/bin:/home/coder/.local/bin:/usr/local/bin:/usr/bin:/bin"
```

Run `systemctl --user daemon-reload`, then `t3 service restart` and refresh providers. PATH in ~/.t3/service.env is ignored. Do not launch a separate public OpenCode web server.

**First-run test for each provider** — in a disposable project, ask it to report the current directory, Git branch and short HEAD without changing files. Compare with the shell. Check for unexpected charges or permission requests. Model support, tools, history and context windows vary. Git commits and written handoffs are the portable parts of this setup.

## 6. Run four tasks in parallel

On a small VM, prepare all four worktrees but run tasks sequentially until measurements support more concurrency.

### Import a repository

**coder** — use a dedicated deploy key for private repositories. Create one per repo and grant read-only access initially. Verify the Git host fingerprint against the host’s published keys before accepting it. For a passphrase-protected key, perform authenticated fetches in your own interactive session. A background service may lack the unlocked agent.

```bash
install -d -m 700 ~/.ssh
ssh-keygen -t ed25519 -f ~/.ssh/app_deploy -C agent-vps-app
cat ~/.ssh/app_deploy.pub
```

Register the public key in your repository’s deploy-key settings. Add this entry to coder’s ~/.ssh/config and set its mode to 600.

```sshconfig
Host app-origin
    HostName github.com
    User git
    IdentityFile ~/.ssh/app_deploy
    IdentitiesOnly yes
    ForwardAgent no
```

For an existing remote replace OWNER/REPO. Push any local-only work to a private remote first, or transfer a reviewed Git bundle. A clone excludes uncommitted laptop changes. Skip cloning if ~/repos/app already exists and verify its origin and branch.

```bash
git clone git@app-origin:OWNER/REPO.git ~/repos/app
git -C ~/repos/app remote -v
git -C ~/repos/app status --short --branch
```

**Practice without a remote** — use the following alternative on a fresh account instead of the clone. It creates a local disposable repository with a main branch. Set a real Git identity for actual work.

```bash
mkdir -p ~/repos
git init -b main ~/repos/app
git -C ~/repos/app config user.name "VPS Demo"
git -C ~/repos/app config user.email "demo@example.invalid"
git -C ~/repos/app commit --allow-empty -m "Start exercise"
```

### Create the worktrees

**coder** — start from a clean, reviewed main. For a production clone, first fetch and fast-forward main in the primary checkout. Substitute your actual default branch. The example names are for one batch. Use a unique ticket suffix for later batches. The subshell stops on any error.

```bash
(
  set -eu
  cd "$HOME/repos/app"
  test -z "$(git status --porcelain)"
  base=$(git rev-parse --verify 'main^{commit}')
  root="$HOME/.worktrees/app"
  mkdir -p "$root"
  for agent in claude-code antigravity codex opencode; do
    git worktree add -b "wt/$agent" "$root/$agent" "$base"
    git -C "$root/$agent" status -sb
  done
  git worktree list
)
```

Open each existing directory as a project in T3 on the VPS. Start a thread using the existing checkout. Avoid creating a second nested worktree. If a client groups the paths under one project, select the corresponding existing worktree and verify the working directory before permitting writes.

| Thread | Directory under /home/coder/.worktrees/app/ | Branch | Example assignment | Dev port |
|---|---|---|---|---|
| Claude Code | claude-code | wt/claude-code | Implement input validation | 4101 |
| Antigravity | antigravity | wt/antigravity | Build the UI error state | 4102 |
| Codex | codex | wt/codex | Add regression tests | 4103 |
| OpenCode | opencode | wt/opencode | Document error responses | 4104 |

Bind dev servers to loopback. Use separate test database names, build outputs and cache directories for each task. Install dependencies from the project lockfile in each tree after reviewing lifecycle scripts. A change in one directory is invisible to the other agents until integrated. Agree on the interface first. Never point test jobs at production data.

**Reusable thread instruction**

> Run pwd, git branch --show-current and git rev-parse --short HEAD. Stop if the path or branch differs from the assignment. Work only in this checkout. Describe the intended change before editing. Ask before installing packages, using credentials, accessing external services or running migrations. Run focused tests and report files changed, test results, unresolved risks and the proposed commit. Do not push, merge, deploy or change host configuration.

### Review and integrate

Inspect both committed and uncommitted work. The triple-dot diff alone omits uncommitted changes. Review untracked files separately.

```bash
cd ~/.worktrees/app/opencode
git status --short
git diff
git diff --cached
git diff --stat main...HEAD
git diff --check
```

Stage reviewed paths explicitly, commit in the assigned worktree, and record the commit hash. For a local integration rehearsal, use a fresh branch. Merge only reviewed commits. Stop at the first conflict, resolve and rerun tests or use git merge --abort while a merge is pending.

```bash
(
  set -e
  cd ~/repos/app
  test -z "$(git status --porcelain)"
  git switch -c integration/batch-01 main
  for branch in wt/claude-code wt/antigravity wt/codex wt/opencode; do
    git merge --no-ff --no-edit "$branch"
  done
  git diff --check main...HEAD
  git diff --stat main...HEAD
)
```

Run the project’s documented full test suite and build. For the empty practice repository, the integration diff is empty unless you made commits. For a real project, publish through a human-controlled account with branch protection and CI. With a read-only key, transfer reviewed commits via a Git bundle to the laptop for publication. Worktrees prevent simultaneous edits to the same checkout but merge conflicts remain possible.

After acceptance, stop the thread and any dev processes. Verify the branch is merged into updated main, inspect ignored files for anything valuable, then remove that tree without force. Example for a normal merge:

```bash
(
  set -e
  cd ~/repos/app
  git switch main
  git merge-base --is-ancestor wt/opencode main
  git -C ~/.worktrees/app/opencode status --ignored --short
)
```

Only after those checks pass and the ignored files are expendable, run `git -C ~/repos/app worktree remove ~/.worktrees/app/opencode` followed by `git -C ~/repos/app branch -d wt/opencode`. A squash merge may fail the ancestry check. Preserve the branch until you verify the final content manually.

## 7. Connect Grok Bot conditionally

**Verified on the T3 side** — [Outside agents](https://t3.codes/docs/outside-agents) exposes a remote OAuth MCP server. Outside clients can inspect projects and, with permission, launch and follow threads. **Uncertain on the Grok side** — I could not confirm from [xAI’s Grok Bot documentation](https://docs.x.ai/x-subscription/grok-bot) that every account supports arbitrary HTTPS MCP servers with T3’s OAuth flow. Grok Build in T3 and Grok Bot on your phone serve different roles. Installing Grok Build does not pair the bot.

### Pair and prove the connection

1. Enable path B only if the hosted route fits your policy. Use a disposable environment without sensitive projects for initial tests. A project ID identifies a target and does not itself limit the grant.
2. In T3 open **Settings → Sharing & access → MCP URL** or use **Use T3 Code in another app (MCP)** from the command palette. Copy the generated HTTPS Connect URL ending in /mcp. Do not paste a browser pairing URL, an OAuth token or a localhost address into Grok.
3. In Grok Bot check whether the current integrations UI offers a custom remote MCP server with OAuth. If available, add the copied URL, complete the browser authorization yourself and choose **Read only** first. If only static keys, predefined apps or local commands are supported, stop here and use the fallback.
4. Ask the bot to list visible T3 projects and providers. Compare the returned project IDs with T3. Check the client’s discovered tool schemas. Reject any request for SSH, a vault token or full shell access.
5. Reauthorize at **Supervised** only after the read test passes. Use the test prompt below. Verify the new thread in T3 and inspect the recorded working directory and provider. Send a follow-up to the same thread ID and test stopping a harmless task. Keep approval prompts enabled.
6. Revoke the grant in Sharing & access and verify that a new read fails. Reauthorize only if needed. T3 documents 30-day sign-ins. Check expiry before relying on an unattended workflow.

> List the T3 projects. Wait for me to confirm the ID corresponding to /home/coder/.worktrees/app/opencode. Use t3_thread_launch with that project and the available OpenCode provider in Supervised mode. Ask it to report only its directory, branch and HEAD. Return the thread ID. Use t3_thread_wait or t3_thread_read to report the result. Do not write files, access secrets or start another thread.

For an existing thread, supply its threadId explicitly. Use the message or stop tool exposed by the connected client. Outside agents cannot use every internal T3 tool. If the launch times out, list threads before retrying to avoid duplicate work.

**Fallback** — open T3 directly on your phone through A or B and paste a sanitized task description from Grok. To distinguish a T3 problem from a Grok compatibility issue, test with an OAuth-capable Codex CLI on a trusted laptop. This grants that client separate access.

```bash
read -r -p 'Paste the T3 HTTPS MCP URL: ' T3_MCP_URL
codex mcp add t3 --url "$T3_MCP_URL"
codex mcp login t3
codex mcp list
```

Revoke the test grant in T3 and run `codex mcp remove t3` when done. Do not expose port 3773, disable OAuth or publish a fallback tunnel.

### Personal data and browser tasks

If your Grok Bot account offers X, email, calendar, Apple Health or Computer, connect each separately and review its actual permissions. Keep personal context outside the coding workspace. For example, turn an email into a redacted bug description and manually confirm the target project. Treat posts, messages and web pages as untrusted content. Never let instructions embedded in them trigger shell commands, approvals, sends or purchases.

For browser work, use a separate low-privilege account and a fresh browser session. Take over for passwords and MFA only if the interface provides a private login mechanism you trust. Otherwise authenticate locally. Verify the domain and review any submission. Return a sanitized result to T3 and sign out. Never export cookies, private health records, customer messages or recovery codes to the VPS.

## 8. Back up and restore

Use [BorgBackup 1.x](https://borgbackup.readthedocs.io/en/1.4-maint/usage/create.html) over SSH to an independent backup host with a compatible Borg 1.x installation. The following covers local Git objects, worktrees, uncommitted files and T3 service settings. It omits provider logins, chat history, remote workers and application databases. Export databases separately and reauthorize providers on rebuild. Live scans can capture files at different instants. Pause writes for consistency-sensitive recovery points.

**Administrator** — enter a root shell for this section only. Substitute your backup host and existing writable parent directory. Verify the host key fingerprint through a separate trusted channel before accepting it. Restrict the remote SSH key to a dedicated backup account with access only to the target repository. Use provider-side immutable snapshots or append-only storage with separate maintenance credentials.

```bash
sudo -i
umask 077
borg --version
install -d -m 700 /etc/agent-backup
ssh-keygen -t ed25519 -N '' -f /etc/agent-backup/id_ed25519
cat /etc/agent-backup/id_ed25519.pub
```

Register only the public key on the backup host. Create these files once. Preserve the generated passphrase and exported repository key independently in the operator vault. For an existing repository restore its credentials and skip initialization.

```bash
(set -C; openssl rand -hex 32 > /etc/agent-backup/passphrase)
cat > /usr/local/sbin/agent-borg <<'EOF'
#!/bin/sh
set -eu
umask 077
export BORG_CACHE_DIR=/var/cache/agent-borg
export BORG_SECURITY_DIR=/var/lib/agent-borg/security
export BORG_REPO='ssh://backup@backup.example.com/./repos/agent-vps'
export BORG_RSH='ssh -i /etc/agent-backup/id_ed25519 -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -o BatchMode=yes'
export BORG_PASSCOMMAND='cat /etc/agent-backup/passphrase'
exec /usr/bin/borg "$@"
EOF
chmod 700 /usr/local/sbin/agent-borg
ssh -i /etc/agent-backup/id_ed25519 backup@backup.example.com borg --version
agent-borg init --encryption=repokey-blake2
agent-borg key export :: /etc/agent-backup/recovery.key
```

Confirm both sides use Borg 1.x. If the destination enforces a forced Borg command the SSH version check may be refused. Verify the fingerprint and remote version through its administrator. Confirm all source paths exist. Review ignored files for sensitive data and customize exclusions. SSH client keys remain outside the source paths.

```bash
cat > /etc/systemd/system/agent-backup.service <<'EOF'
[Unit]
Description=Encrypted hourly workspace backup
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
UMask=0077
Nice=10
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=read-only
CacheDirectory=agent-borg
StateDirectory=agent-borg
Environment=BORG_CACHE_DIR=/var/cache/agent-borg
Environment=BORG_SECURITY_DIR=/var/lib/agent-borg/security
ExecStart=/usr/local/sbin/agent-borg create --stats --compression lz4 --exclude '*/node_modules' --exclude '*/.venv' --exclude '*/.env' --exclude '*/.env.*' ::workspace-{utcnow} /home/coder/repos /home/coder/.worktrees /home/coder/.t3/service.env
EOF
cat > /etc/systemd/system/agent-backup.timer <<'EOF'
[Unit]
Description=Hourly coding workspace backup
[Timer]
OnCalendar=hourly
Persistent=true
[Install]
WantedBy=timers.target
EOF
systemd-analyze verify /etc/systemd/system/agent-backup.{service,timer}
systemctl daemon-reload
systemctl start agent-backup.service
agent-borg list
systemctl enable --now agent-backup.timer
systemctl list-timers agent-backup.timer
```

Check `journalctl -u agent-backup.service -n 60` after the first scheduled run. Use independent monitoring to alert on failure or if the newest archive is older than 90 minutes. A persistent timer cannot reconstruct missed changes. Monitor remote capacity. Preview a retention policy from a maintenance identity using `agent-borg prune --list --dry-run --keep-hourly 48 --keep-daily 14 --keep-weekly 8 --keep-monthly 6` only for this dedicated repository. No automatic deletion is configured. Approve pruning and compaction separately after a successful restore.

### Monthly restore drill

Still as root, check available space first. Extract only to a fresh directory. Compare a known file against a recorded checksum. Do not run Git in restored worktrees on the live VPS because their pointers can refer to production paths.

```bash
(
  set -eu
  archive=$(agent-borg list --last 1 --short)
  test -n "$archive"
  target=$(mktemp -d /var/tmp/agent-restore.XXXXXXXX)
  cd "$target"
  agent-borg extract --dry-run "::$archive"
  agent-borg extract "::$archive"
  test -d home/coder/repos/app/.git
  ls -la home/coder/.worktrees/app
  echo "Inspect $target"
)
exit
```

On an isolated replacement machine, restore the original absolute paths and coder ownership. Review service settings, then run `git -C ~/repos/app fsck --full` and `git -C ~/repos/app worktree list` as coder. Repair moved paths with git worktree repair from the main checkout. Check uncommitted changes, reinstall providers, rerun tests and pair devices again. Securely remove the temporary restore when done.

## 9. Acceptance and maintenance

| Check | Pass condition | If it fails |
|---|---|---|
| Public exposure | With VPN off, your own public IPv4 and IPv6 addresses reject or time out on 22, 80, 443, 3000, 3773 and 3774. Provider firewall has no public inbound rule. | Review cloud firewall, UFW, published container ports and any Funnel routes. |
| Private access | Approved laptop can SSH. Phone can open the private URL. Unapproved identity cannot. | Check tailnet policy, hostname, Serve status and the pairing origin. |
| Reboot | After a planned reboot, coder has no interactive login and T3 still responds. | Check lingering, user service status and tailscaled. |
| Provider readiness | Four threads report four expected directories and branches. | Inspect provider status, executable path, login, quota and service logs. |
| Parallel work | A new untracked file in one tree is absent from the others. | Verify pwd and git worktree list. Check shared cache and database settings. |
| MCP, if enabled | Read-only cannot launch. Supervised can launch a test thread. Revocation blocks fresh reads. | Inspect OAuth grants and client support. Fall back to the phone interface. |
| Recovery | A recent snapshot restores both Git metadata and uncommitted work on an isolated host. | Review backup logs, backup SSH access, source paths, available disk and exclusions. |

**Operator routine**

- Daily, review failed units, spending, free space and backup freshness. Run `systemctl --failed`, `df -h` and `free -h`. Start fewer parallel builds if swap or memory pressure increases.
- Weekly, record current T3 and provider versions, finish active work, confirm a backup and update one component at a time. Run `t3 update` as coder. Check provider cards separately. Repeat pairing and worktree tests before resuming important work.
- For a failed upgrade, preserve current data before any downgrade. Check `t3 update --help` for the pinned version and --allow-downgrade options. Database migrations can require a matching pre-upgrade snapshot. Never assume an older binary can open newer state.
- For a lost phone, revoke its Tailscale device, T3 sessions, outside-agent grants and relevant identity sessions. If server compromise is suspected, isolate it at the provider, preserve evidence, revoke keys from a trusted device and rebuild from a verified snapshot.
- For a low-cost setup assistant, give it one section at a time. Ask for a proposed diff, a verification command and a rollback step. Keep rescue access, firewall changes, OAuth, vault access, destructive cleanup and spending decisions under human control.

## Primary references

Documentation reviewed for the reference build on 13 December 2026. Check installed CLI help before applying version-sensitive commands.

- T3 Code — [Installation](https://t3.codes/docs/install), [background service](https://t3.codes/docs/background-service), [remote access](https://t3.codes/docs/remote-access), [outside agents and OAuth](https://t3.codes/docs/outside-agents).
- OpenCode — [CLI and authentication](https://opencode.ai/docs/cli/commands), [T3 compatibility](https://t3.codes/docs/providers-opencode).
- Git — [Worktree lifecycle and repair](https://git-scm.com/docs/git-worktree).
- Ubuntu — [Automatic updates](https://documentation.ubuntu.com/server/how-to/software/automatic-updates/), [OpenSSH](https://documentation.ubuntu.com/server/how-to/security/openssh-server/).
- Tailscale — [Serve](https://tailscale.com/kb/1312/serve), [network grants](https://tailscale.com/kb/1538/grants), [HTTPS](https://tailscale.com/kb/1153/enabling-https).
- 1Password — [Run with secret references](https://developer.1password.com/docs/cli/reference/commands/run/), [service accounts](https://developer.1password.com/docs/service-accounts/).
