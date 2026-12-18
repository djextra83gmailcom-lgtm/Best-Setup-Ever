[CmdletBinding()]
param(
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$BackupRoot = Join-Path $env:USERPROFILE ".config\best-setup-backups\$Stamp"

$WmMode = $null # null | "all" | "none"

function Ask-YesNo([string]$Prompt, [bool]$DefaultYes = $true) {
  $hint = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
  $ans = Read-Host "$Prompt $hint"
  if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
  return ($ans -match "^(y|yes)$")
}

function Ask-WmChoice([string]$WmName) {
  if ($script:WmMode -eq "all")  { return $true }
  if ($script:WmMode -eq "none") { return $false }

  while ($true) {
    $ans = Read-Host "Install WM [$WmName]? (y/n/all) [y]"
    if ([string]::IsNullOrWhiteSpace($ans)) { return $true }
    switch ($ans.ToLowerInvariant()) {
      "y"   { return $true }
      "yes" { return $true }
      "n"   { return $false }
      "no"  { return $false }
      "all" { $script:WmMode = "all"; return $true }
      "none"{ $script:WmMode = "none"; return $false }
      default { Write-Host "🤔 Type y, n, or all." }
    }
  }
}

function Run-Cmd([string]$Label, [scriptblock]$Block) {
  if ($DryRun) {
    Write-Host "🧪 [dry-run] $Label"
  } else {
    & $Block
  }
}

function Backup-Target([string]$Path, [string]$Label) {
  if (Test-Path $Path) {
    Run-Cmd "Backup $Label -> $BackupRoot\$Label" {
      New-Item -ItemType Directory -Force -Path $BackupRoot | Out-Null
      Move-Item -Path $Path -Destination (Join-Path $BackupRoot $Label) -Force
    }
    Write-Host "📦 Backed up $Label -> $BackupRoot"
  }
}

function Install-WingetPkg([string]$Id, [string]$Label) {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "⚠️  winget not found — install $Label manually."
    return
  }
  Run-Cmd "winget install $Id ($Label)" {
    winget install --id $Id --exact --accept-source-agreements --accept-package-agreements --silent
  }
}

function Copy-RepoDir([string[]]$RelCandidates, [string]$Dest, [string]$Label, [bool]$IsWm = $false) {
  $src = $null
  foreach ($rel in $RelCandidates) {
    $p = Join-Path $Root $rel
    if (Test-Path $p) { $src = $p; break }
  }
  if (-not $src) {
    Write-Host "⏭️  $Label not found in repo (skipped)"
    return
  }

  $shouldInstall = if ($IsWm) { Ask-WmChoice $Label } else { Ask-YesNo "Install $Label config?" $true }
  if (-not $shouldInstall) {
    Write-Host "⏭️  Skipped $Label"
    return
  }

  Backup-Target $Dest $Label
  Run-Cmd "Copy $src -> $Dest" {
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    Copy-Item -Path (Join-Path $src "*") -Destination $Dest -Recurse -Force
  }
  Write-Host "✅ Installed $Label"
}

Write-Host "✨ Best-Setup-Ever Windows Installer (SleepyCatHey WM Edition) ✨"
if ($DryRun) { Write-Host "🧪 Dry-run mode active — no changes will be made." }

# 1. Essentials: git + Nerd Fonts
if (Ask-YesNo "Install Git (auto via winget)?" $true) {
  Install-WingetPkg "Git.Git" "Git"
}
if (Ask-YesNo "Install Nerd Fonts (JetBrainsMono NF via winget)?" $true) {
  Install-WingetPkg "DEVCOM.JetBrainsMonoNerdFont" "JetBrainsMono Nerd Font"
}

# 2. WMs (y / n / all)
Copy-RepoDir @("Windows\glazewm", "windows\glazewm", "Windows\GlazeWM") (Join-Path $env:USERPROFILE ".glzr\glazewm") "GlazeWM" $true
Copy-RepoDir @("Windows\yasb", "windows\yasb", "Windows\YASB")             (Join-Path $env:USERPROFILE ".config\yasb")     "YASB"    $true

# 3. cava, PowerShell configs, other
Copy-RepoDir @("Windows\cava", "windows\cava") (Join-Path $env:USERPROFILE ".config\cava") "cava" $false

$psProfileDest = Split-Path -Parent $PROFILE
Copy-RepoDir @(
  "Windows\powershell", "windows\powershell",
  "Windows\PowerShell", "Windows\pwsh"
) $psProfileDest "PowerShell" $false

Copy-RepoDir @("Windows\other", "windows\other", "Windows\extras") (Join-Path $env:USERPROFILE ".config\best-setup-other") "other" $false

# 4. Credits check
$credits = Join-Path $Root "credits.md"
if ((Test-Path $credits) -and (Ask-YesNo "Show credits.md?" $false)) {
  Write-Host "---"
  Get-Content $credits
  Write-Host "---"
}

Write-Host "🎉 Windows setup complete! Backups (if any): $BackupRoot"
