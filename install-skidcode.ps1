$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repo = 'grim-technologies-arch/SkidCode'
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { $null }
$installDir = Join-Path $env:USERPROFILE '.skidcode\bin'
$targetExe = Join-Path $installDir 'skidcode.exe'

function Download-Fast {
  param(
    [Parameter(Mandatory = $true)][string]$Url,
    [Parameter(Mandatory = $true)][string]$OutFile,
    [int]$Streams = 8
  )
  $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
  if (-not $curl) {
    Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    return
  }

  $headLines = & $curl.Source -sIL $Url 2>$null
  $finalUrl = $Url
  $totalBytes = 0L
  $acceptRanges = $false

  foreach ($line in $headLines) {
    if ($line -match '^location:\s*(.+)$') {
      $loc = $Matches[1].Trim()
      if ($loc -match '^https?://') { $finalUrl = $loc }
    } elseif ($line -match '^content-length:\s*(\d+)') {
      $val = [int64]$Matches[1]
      if ($val -gt 0) { $totalBytes = $val }
    } elseif ($line -match '^accept-ranges:\s*bytes') {
      $acceptRanges = $true
    }
  }

  if ($acceptRanges -and $totalBytes -gt 8388608 -and $Streams -gt 1) {
    $partDir = Join-Path $env:TEMP ("skid-dl-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $partDir | Out-Null
    try {
      $chunk = [int64][Math]::Ceiling($totalBytes / $Streams)
      $jobs = @()
      for ($i = 0; $i -lt $Streams; $i++) {
        $start = $i * $chunk
        if ($start -ge $totalBytes) { break }
        $end = [Math]::Min(($i + 1) * $chunk - 1, $totalBytes - 1)
        $partFile = Join-Path $partDir ("part-$i.bin")
        $proc = Start-Process -FilePath $curl.Source -ArgumentList @(
          '-fsSL', '--retry', '3', '--range', "$start-$end", '-o', $partFile, $finalUrl
        ) -NoNewWindow -PassThru
        $jobs += [PSCustomObject]@{ Proc = $proc; File = $partFile }
      }

      while ($jobs.Proc.HasExited -contains $false) {
        $doneBytes = 0L
        foreach ($j in $jobs) {
          if (Test-Path -LiteralPath $j.File) {
            $doneBytes += (Get-Item -LiteralPath $j.File).Length
          }
        }
        $pct = [Math]::Min(100, [int](($doneBytes * 100) / $totalBytes))
        $mbDone = [Math]::Round($doneBytes / 1MB, 1)
        $mbTotal = [Math]::Round($totalBytes / 1MB, 1)
        Write-Host "`r  Downloading: $mbDone / $mbTotal MB ($pct%)   " -NoNewline -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 250
      }
      Write-Host ''

      $failed = $jobs | Where-Object { $_.Proc.ExitCode -ne 0 }
      if (-not $failed) {
        $outStream = [System.IO.File]::Open($OutFile, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
        try {
          foreach ($j in $jobs) {
            $inStream = [System.IO.File]::OpenRead($j.File)
            try { $inStream.CopyTo($outStream) } finally { $inStream.Dispose() }
          }
        } finally {
          $outStream.Dispose()
        }
        if ((Get-Item -LiteralPath $OutFile).Length -eq $totalBytes) {
          return
        }
      }
    } finally {
      Remove-Item -LiteralPath $partDir -Recurse -Force -ErrorAction SilentlyContinue
    }
  }

  & $curl.Source -fL --retry 3 --progress-bar -o $OutFile $Url
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $OutFile -PathType Leaf)) {
    throw "Download failed for $Url"
  }
}

Write-Host '[1/3] Installing SkidCode CLI...' -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $installDir | Out-Null

$localExe = if ($scriptDir) { Join-Path $scriptDir 'skidcode.exe' } else { $null }
if ($localExe -and (Test-Path -LiteralPath $localExe -PathType Leaf)) {
  Copy-Item -LiteralPath $localExe -Destination $targetExe -Force
} else {
  $r2Url = 'https://pub-9415325c95a74534af0a42ea9cc876bc.r2.dev/skidcode-win-x64.zip'
  $ghUrl = "https://github.com/$repo/releases/latest/download/skidcode-win-x64.zip"
  $tmpZip = Join-Path $env:TEMP 'skidcode-win-x64.zip'
  Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
  Write-Host "  Downloading skidcode-win-x64.zip (~93 MB) from Cloudflare R2..." -ForegroundColor Yellow
  try {
    Download-Fast -Url $r2Url -OutFile $tmpZip -Streams 8
  } catch {
    Write-Host "  Cloudflare R2 failed, falling back to GitHub Releases..." -ForegroundColor Yellow
    Download-Fast -Url $ghUrl -OutFile $tmpZip -Streams 8
  }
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
  Download-Fast -Url 'https://downloads.cloudflareclient.com/v1/download/windows/ga' -OutFile $msi -Streams 4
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
