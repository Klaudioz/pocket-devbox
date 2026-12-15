# Pocket Devbox

Start on a Mac, continue on an iPhone, and return to the same Rex session. Adding a device leaves the cloud workspace running.

```mermaid
flowchart TD
    D["Private dotfiles"] -->|Run bootstrap.sh| Mac["New Mac · Rex"]
    Phone["New iPhone · Rex"] -->|Sign in and pair| VPN["Tailscale · Owner only"]
    Mac -->|Sign in| VPN
    subgraph VPS["OVHcloud IaaS · VPS-3"]
        Server["Rex Server on Ubuntu 24.04"] --> Session["Persistent session"]
        Session --> Agents["Coding agents"]
        Session --> Files["Project files"]
    end
    VPN <--> Server
    Git["GitHub"] <-->|Push and pull| Files
    Backup["Encrypted backups"] -. Restore .-> Files
```

**[New Mac or iPhone](SETUP.md#pair-an-iphone-and-a-mac)** — The private dotfiles restore Mac tools and Rex settings. On iPhone, sign in to Tailscale through Rex and pair with the existing server.

**[Replacement VPS](SETUP.md#replace-the-vps)** — Provision a new VPS-3 on OVHcloud’s infrastructure as a service (IaaS), run `setup.sh`, then recover projects from GitHub and encrypted backups.

**Status** — VPS provisioning and backup setup are manual. Live deployment, handoff and recovery still need testing.

[Set up the VPS](SETUP.md#set-up-the-linux-account) · [Test the handoff](SETUP.md#work-and-hand-off) · [Optional local Mac development](SETUP.md#optional-local-mac-development)
