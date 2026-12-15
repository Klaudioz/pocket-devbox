# Pocket Devbox

Start a coding session on your Mac, continue on your iPhone while the Mac sleeps, then reopen the same session on either device.

```mermaid
flowchart TD
    Mac["Rex on Mac"] <--> VPN["Tailscale · Owner only"]
    Phone["Rex on iPhone"] <--> VPN
    subgraph VPS["OVHcloud VPS-3 · Ubuntu 24.04 LTS"]
        Server["Rex Server"] --> Session["Persistent terminal session"]
        Session --> Agents["Coding agents"]
        Session --> Files["Project files"]
    end
    VPN <--> Server
    Files <-->|Push and pull| GitHub["GitHub"]
```

**Status** — Setup scripts are ready. Live deployment and device handoff still need testing.

[Set up the VPS](SETUP.md#set-up-the-linux-account) · [Pair devices or restore a Mac](SETUP.md#pair-an-iphone-and-a-mac) · [Test the handoff](SETUP.md#work-and-hand-off) · [Recovery](SETUP.md#recovery-checks)

[Local Mac development](SETUP.md#optional-local-mac-development) is optional for projects that need Xcode.
