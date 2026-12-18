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

### From an approved task to running code

[t3-kanvas](https://github.com/Klaudioz/t3-kanvas) closes the loop. The VPS has no push access. The computer where your app runs, macOS, Windows or Linux, merges the verified commit, runs it and confirms it.

```mermaid
sequenceDiagram
    actor You
    participant K as Kanvas · VPS
    participant C as Controller and T3 · VPS
    participant M as merge.py · Your computer
    participant G as GitHub
    participant P as pull.py · Your computer
    You->>K: Approve a task
    C->>K: Claim it, run an agent in a worktree
    C->>C: Checks, repairs, AI review
    C->>K: Approved, or Review for you
    M->>C: Every minute over SSH: fetch the verified commit
    M->>G: Push and merge into main
    P->>G: Every minute: fetch main
    P->>P: Fast-forward, install, restart the app, check it
    M->>G: Confirm checks and the restart, or revert the merge
    C->>G: Fetch the new base, start the next task
```

Agents never push, and broken merges revert themselves. Whatever reaches `main` runs on that computer with your credentials, so keep the review rules and `person_paths` strict. See [working without a person](https://github.com/Klaudioz/t3-kanvas#working-without-a-person), [merging from the board](https://github.com/Klaudioz/t3-kanvas#merging-from-the-board) and [updating your own checkouts](https://github.com/Klaudioz/t3-kanvas#updating-your-own-checkouts).

**[Add a device](SETUP.md#pair-an-iphone-and-a-mac)** — Restore a Mac from private dotfiles or pair an iPhone in Rex. No SSH tunnel, T3 client or T3 Connect account is required.

**[Replace the VPS](SETUP.md#replace-the-vps)** — Rebuild the server, reconnect the agents and recover work from GitHub and backups.

**Status** — VPS provisioning and backups are manual. The Linux integration and phone handoff still need live testing.

[Set up Rex](SETUP.md#set-up-the-linux-account) · [Run t3-kanvas](SETUP.md#run-t3-kanvas) · [Test the handoff](SETUP.md#work-and-hand-off) · [Optional local Mac development](SETUP.md#optional-local-mac-development)
