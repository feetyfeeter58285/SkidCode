# SkidCode

Custom OpenCode CLI build with:
- **SkidCode** branding (`SKIDCODE` TUI banner & terminal title)
- **`/skidsettings`** (`skidcode`, `skid`) slash command for managing dependencies (Cloudflare WARP client) and switching default jailbreak/agent profiles (`/jailbreak`)
- **`epileptic.md`** installed and selected as the default primary agent across sessions
- **Automatic WARP / Tor IP rotation** on `provider.go-limit` / `provider.free-limit` errors (and manual `/rotate` command)

## Quick Install (Windows)

Run `install-skidcode.bat` (or `powershell -ExecutionPolicy Bypass -File .\install-skidcode.ps1`).

## Build from Source

Requires [Bun](https://bun.sh):

```bat
cd src
set HUSKY=0
bun install
set OPENCODE_CHANNEL=latest
set OPENCODE_TARGET=windows-x64-baseline
bun run --cwd packages/cli build --skip-install --skip-web-ui
```
