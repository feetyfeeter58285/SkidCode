$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repo = 'grim-technologies-arch/SkidCode'
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { $null }
$installDir = Join-Path $env:USERPROFILE '.skidcode\bin'
$targetExe = Join-Path $installDir 'skidcode.exe'

function Download-Fast {
  param(
    [Parameter(Mandatory = $true)][string]$Url,
    [Parameter(Mandatory = $true)][string]$OutFile
  )
  $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
  if ($curl) {
    & $curl.Source -fL --http1.1 --retry 3 --progress-bar -o $OutFile $Url
    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutFile -PathType Leaf)) {
      return
    }
  }
  Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
}

Write-Host '[1/3] Installing SkidCode CLI...' -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $installDir | Out-Null

$localExe = if ($scriptDir) { Join-Path $scriptDir 'skidcode.exe' } else { $null }
if ($localExe -and (Test-Path -LiteralPath $localExe -PathType Leaf)) {
  Copy-Item -LiteralPath $localExe -Destination $targetExe -Force
} else {
  $zipUrl = "https://github.com/$repo/releases/latest/download/skidcode-win-x64.zip"
  $tmpZip = Join-Path $env:TEMP 'skidcode-win-x64.zip'
  Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
  Write-Host "  Downloading skidcode-win-x64.zip (~93 MB) from GitHub Releases..." -ForegroundColor Yellow
  Download-Fast -Url $zipUrl -OutFile $tmpZip
  Write-Host "  Extracting skidcode.exe..." -ForegroundColor Yellow
  $tar = Get-Command tar.exe -ErrorAction SilentlyContinue
  if ($tar) {
    & $tar.Source -xf $tmpZip -C $installDir
    if ($LASTEXITCODE -ne 0) { throw "tar extraction failed with exit code $LASTEXITCODE" }
  } else {
    Expand-Archive -LiteralPath $tmpZip -DestinationPath $installDir -Force
  }
  Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
}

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
$agentsDir = Join-Path $env:USERPROFILE '.config\opencode\agents'
$epilepticDst = Join-Path $agentsDir 'epileptic.md'
New-Item -ItemType Directory -Force -Path $agentsDir | Out-Null

$epilepticSrc = if ($scriptDir) { Join-Path $scriptDir 'epileptic.md' } else { $null }
if ($epilepticSrc -and (Test-Path -LiteralPath $epilepticSrc -PathType Leaf)) {
  $raw = Get-Content -LiteralPath $epilepticSrc -Raw -Encoding UTF8
} else {
  $rawUrl = "https://raw.githubusercontent.com/$repo/main/epileptic.md"
  Write-Host "  Downloading epileptic.md..." -ForegroundColor Yellow
  $raw = (Invoke-WebRequest -Uri $rawUrl -UseBasicParsing).Content
}

if ($raw -notmatch '^\s*---\r?\n') {
  $frontmatter = "---`ndescription: Default SkidCode profile (all models)`nmode: primary`n---`n`n"
  Set-Content -LiteralPath $epilepticDst -Value ($frontmatter + $raw) -Encoding UTF8 -NoNewline
} else {
  Set-Content -LiteralPath $epilepticDst -Value $raw -Encoding UTF8 -NoNewline
}
Write-Host "  Installed $epilepticDst" -ForegroundColor Green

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
  Download-Fast -Url 'https://downloads.cloudflareclient.com/v1/download/windows/ga' -OutFile $msi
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
