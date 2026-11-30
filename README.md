# SkidCode

Custom OpenCode CLI build with:
- **SkidCode** branding (`SKIDCODE` TUI banner & terminal title)
- **`/skidsettings`** (`skidcode`, `skid`) slash command for managing dependencies (Cloudflare WARP client) and switching default jailbreak/agent profiles (`/jailbreak`)
- **`epileptic.md`** installed and selected as the default primary agent across sessions
- **Automatic WARP / Tor IP rotation** on `provider.go-limit` / `provider.free-limit` errors (and manual `/rotate` command)

## One-Line Install (Windows, No Build Required)

Run this in PowerShell:

```powershell
irm https://raw.githubusercontent.com/grim-technologies-arch/SkidCode/main/install-skidcode.ps1 | iex
```

This downloads the prebuilt `skidcode.exe` from [GitHub Releases](https://github.com/grim-technologies-arch/SkidCode/releases/latest), adds it to your User `PATH`, installs `epileptic.md` as the default agent, and installs Cloudflare WARP if missing.

Then open a new terminal and run:

```bat
skidcode
```

## Build from Source (Optional)

Requires [Bun](https://bun.sh):

```bat
cd src
set HUSKY=0
bun install
set OPENCODE_CHANNEL=latest
set OPENCODE_TARGET=windows-x64-baseline
bun run --cwd packages/cli build --skip-install --skip-web-ui
```
