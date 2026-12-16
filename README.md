# Pocket Devbox

**Rex is the only app you open to code.** Start a thread on your Mac, reply or approve changes on your iPhone while the Mac is offline, then return to the same thread.

```mermaid
flowchart TD
    D["Private dotfiles"] -->|bootstrap.sh| Mac["Rex on Mac"]
    Mac <--> VPN["Tailscale · Owner only"]
    Phone["Rex on iPhone"] <--> VPN
    subgraph VPS["OVHcloud IaaS · VPS-3 · Ubuntu 24.04"]
        Rex["Rex Server"] <--> Bridge["tr3x · One tab per thread"]
        Bridge <--> T3["T3 Code · Headless"]
        T3 --> Agents["Claude Code · Codex<br/>OpenCode · Antigravity"]
        Agents --> Files["Project worktrees"]
    end
    VPN <--> Rex
    Files <-->|Push and pull| Git["GitHub"]
    Backup["Encrypted backups"] -. Restore .-> Files
```

**[Add a device](SETUP.md#pair-an-iphone-and-a-mac)** — Restore a Mac from private dotfiles or pair an iPhone in Rex. No T3 client or T3 Connect account is required.

**[Replace the VPS](SETUP.md#replace-the-vps)** — Rebuild the server, reconnect the agents and recover work from GitHub and backups.

**Status** — VPS provisioning and backups are manual. The Linux integration and phone handoff still need live testing.

[Set up Rex](SETUP.md#set-up-the-linux-account) · [Enable tr3x](SETUP.md#enable-tr3x) · [Test the handoff](SETUP.md#work-and-hand-off) · [Optional local Mac development](SETUP.md#optional-local-mac-development)
