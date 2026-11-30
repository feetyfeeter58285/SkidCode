$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$installDir = Join-Path $env:USERPROFILE '.skidcode\bin'
$targetExe = Join-Path $installDir 'skidcode.exe'

$builtExe = "C:\Users\USER\.gemini\antigravity\brain\afd0179c-1b4f-4f2a-bc68-4b28f5a727a1\scratch\focuscode_src\focuscode-main\src\packages\cli\dist\cli-windows-x64-baseline\bin\opencode.exe"
$localExe = Join-Path $scriptDir 'skidcode.exe'
$sourceExe = if (Test-Path -LiteralPath $localExe -PathType Leaf) { $localExe } elseif (Test-Path -LiteralPath $builtExe -PathType Leaf) { $builtExe } else { $null }

if (-not $sourceExe) {
  throw 'skidcode.exe not found next to the installer or in the build output.'
}

Write-Host '[1/3] Installing SkidCode CLI...' -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $installDir | Out-Null
Copy-Item -LiteralPath $sourceExe -Destination $targetExe -Force

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$parts = if ($userPath) { $userPath -split ';' | Where-Object { $_ } } else { @() }
if ($parts -notcontains $installDir) {
  $newPath = (@($installDir) + $parts) -join ';'
  [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
  Write-Host "  Added $installDir to User PATH" -ForegroundColor Green
} else {
  Write-Host "  $installDir already in User PATH" -ForegroundColor DarkGray
}

Write-Host '[2/3] Installing default agent profile (epileptic.md)...' -ForegroundColor Cyan
$epilepticSrc = Join-Path $scriptDir 'epileptic.md'
$agentsDir = Join-Path $env:USERPROFILE '.config\opencode\agents'
$epilepticDst = Join-Path $agentsDir 'epileptic.md'
New-Item -ItemType Directory -Force -Path $agentsDir | Out-Null

if (Test-Path -LiteralPath $epilepticSrc -PathType Leaf) {
  $raw = Get-Content -LiteralPath $epilepticSrc -Raw -Encoding UTF8
  if ($raw -notmatch '^\s*---\r?\n') {
    $frontmatter = "---`ndescription: Default SkidCode profile (all models)`nmode: primary`n---`n`n"
    Set-Content -LiteralPath $epilepticDst -Value ($frontmatter + $raw) -Encoding UTF8 -NoNewline
  } else {
    Copy-Item -LiteralPath $epilepticSrc -Destination $epilepticDst -Force
  }
  Write-Host "  Installed $epilepticDst" -ForegroundColor Green
} else {
  Write-Host '  epileptic.md not found in workspace; skipping.' -ForegroundColor Yellow
}

Write-Host '[3/3] Checking Cloudflare WARP dependency...' -ForegroundColor Cyan
$warpCandidates = @(
  (Join-Path $env:ProgramFiles 'Cloudflare\Cloudflare WARP\warp-cli.exe'),
  (Join-Path $env:LOCALAPPDATA 'Cloudflare\Cloudflare WARP\warp-cli.exe')
)
$x86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
if ($x86) { $warpCandidates = @((Join-Path $x86 'Cloudflare\Cloudflare WARP\warp-cli.exe')) + $warpCandidates }

$warpCli = $warpCandidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
if ($warpCli) {
  Write-Host "  Cloudflare WARP already installed: $warpCli" -ForegroundColor Green
} else {
  Write-Host '  Downloading Cloudflare WARP installer...' -ForegroundColor Yellow
  $msi = Join-Path $env:TEMP 'Cloudflare_WARP_installer.msi'
  Invoke-WebRequest 'https://downloads.cloudflareclient.com/v1/download/windows/ga' -OutFile $msi -UseBasicParsing
  Write-Host '  Installing Cloudflare WARP (accept UAC prompt if shown)...' -ForegroundColor Yellow
  $proc = Start-Process msiexec -ArgumentList @('/i', ('"' + $msi + '"'), '/qn', '/norestart') -Verb RunAs -Wait -PassThru
  Remove-Item $msi -Force -ErrorAction SilentlyContinue
  if (@(0, 3010) -contains $proc.ExitCode) {
    Write-Host '  Cloudflare WARP installed.' -ForegroundColor Green
  } else {
    Write-Host "  WARP installer exited with code $($proc.ExitCode) (you can retry anytime in /skidsettings)." -ForegroundColor Yellow
  }
}

Write-Host ''
Write-Host 'SkidCode installation complete. Open a new terminal and run: skidcode' -ForegroundColor Green
