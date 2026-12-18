# Pocket Devbox

**Everything runs on the VPS and is reached only over Tailscale.** Rex holds your terminals and agent CLIs. T3 Code and Kanvas open in a browser on the tailnet. Start work on your Mac, continue on your iPhone while the Mac is offline, then return to the same session.

```mermaid
flowchart TD
    D["Private dotfiles"] -->|bootstrap.sh| Mac["Rex on Mac"]
    Mac <--> VPN["Tailscale · Owner only"]
    Phone["Rex on iPhone"] <--> VPN
    Browser["Browser · T3 Code and Kanvas"] <--> VPN
    subgraph VPS["OVHcloud IaaS · VPS-3 · Ubuntu 26.04"]
        Rex["Rex Server · own Tailscale node"] --> Shells["Terminals · Claude Code · Codex"]
        Host["Host Tailscale"] --> T3["T3 Code · Headless"]
        Host --> Kanvas["Kanvas boards"]
        Kanvas --> Controller["t3-kanvas controller"] --> T3
        T3 --> Agents["Agent threads"]
        Shells --> Files["Project worktrees"]
        Agents --> Files
    end
    VPN <--> Rex
    VPN <--> Host
    Files <-->|Push and pull| Git["GitHub"]
    Backup["Encrypted backups"] -. Restore .-> Files
```

**[Add a device](SETUP.md#pair-an-iphone-and-a-mac)** — Restore a Mac from private dotfiles or pair an iPhone in Rex. No SSH tunnel, T3 client or T3 Connect account is required.

**[Replace the VPS](SETUP.md#replace-the-vps)** — Rebuild the server, reconnect the agents and recover work from GitHub and backups.

**Status** — VPS provisioning and backups are manual. The Linux integration and phone handoff still need live testing.

[Set up Rex](SETUP.md#set-up-the-linux-account) · [Run t3-kanvas](SETUP.md#run-t3-kanvas) · [Test the handoff](SETUP.md#work-and-hand-off) · [Optional local Mac development](SETUP.md#optional-local-mac-development)
