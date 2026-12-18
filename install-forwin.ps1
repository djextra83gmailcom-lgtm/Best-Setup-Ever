[CmdletBinding()]
param(
  [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Root)) { throw "Root path is empty." }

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
      "y"    { return $true }
      "yes"  { return $true }
      "n"    { return $false }
      "no"   { return $false }
      "all"  { $script:WmMode = "all"; return $true }
      "none" { $script:WmMode = "none"; return $false }
      default { Write-Host "Type y, n, or all." }
    }
  }
}

function Run-Cmd([string]$Label, [scriptblock]$Block) {
  if ($DryRun) {
    Write-Host "[dry-run] $Label"
  } else {
    & $Block
  }
}

function Assert-SafeDest([string]$Dest) {
  if ([string]::IsNullOrWhiteSpace($Dest)) { throw "Refusing empty destination path." }
  $resolved = [System.IO.Path]::GetFullPath($Dest)
  $homeResolved = [System.IO.Path]::GetFullPath($env:USERPROFILE)
  $driveRoot = [System.IO.Path]::GetPathRoot($resolved)
  if ($resolved -eq $homeResolved -or $resolved -eq $driveRoot) {
    throw "Refusing unsafe destination path: $resolved"
  }
}

function Backup-Target([string]$Path, [string]$Label) {
  if (Test-Path $Path) {
    Assert-SafeDest $Path
    $destBackup = Join-Path $BackupRoot $Label
    Run-Cmd "Backup $Label -> $destBackup" {
      New-Item -ItemType Directory -Force -Path $BackupRoot | Out-Null
      Move-Item -Path $Path -Destination $destBackup -Force
    }
    Write-Host "Backed up $Label -> $BackupRoot"
  }
}

function Install-WingetPkg([string]$Id, [string]$Label) {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "winget not found - install $Label manually."
    return
  }
  Run-Cmd "winget install $Id ($Label)" {
    winget install --id $Id --exact --accept-source-agreements --accept-package-agreements --silent
  }
}

function Copy-RepoDir([string[]]$RelCandidates, [string]$Dest, [string]$Label, [bool]$IsWm = $false) {
  Assert-SafeDest $Dest
  $src = $null
  foreach ($rel in $RelCandidates) {
    $p = Join-Path $Root $rel
    if (Test-Path $p) { $src = $p; break }
  }
  if (-not $src) {
    Write-Host "Skipping $Label (not found in repo)"
    return
  }

  $shouldInstall = if ($IsWm) { Ask-WmChoice $Label } else { Ask-YesNo "Install $Label config?" $true }
  if (-not $shouldInstall) {
    Write-Host "Skipped $Label"
    return
  }

  Backup-Target $Dest $Label
  Run-Cmd "Copy $src -> $Dest" {
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    Copy-Item -Path (Join-Path $src "*") -Destination $Dest -Recurse -Force
  }
  Write-Host "Installed $Label"
}

Write-Host "Best-Setup-Ever Windows Installer (SleepyCatHey WT + WM Edition)"
if ($DryRun) { Write-Host "Dry-run mode active - no changes will be made." }

# Auto-installed essentials (no prompts)
Install-WingetPkg "Git.Git" "Git"
Install-WingetPkg "DEVCOM.JetBrainsMonoNerdFont" "JetBrainsMono Nerd Font"

# Optional Windows Terminal app install (asked)
if (Ask-YesNo "Install Windows Terminal app (via winget)?" $true) {
  Install-WingetPkg "Microsoft.WindowsTerminal" "Windows Terminal"
}

# WMs (y / n / all)
Copy-RepoDir @("Windows\glazewm", "windows\glazewm", "Windows\GlazeWM") (Join-Path $env:USERPROFILE ".glzr\glazewm") "GlazeWM" $true
Copy-RepoDir @("Windows\yasb", "windows\yasb", "Windows\YASB")             (Join-Path $env:USERPROFILE ".config\yasb")     "YASB"    $true

# Windows Terminal settings.json (asked)
$wtCandidates = @(
  (Join-Path $Root "Windows\wt\settings.json"),
  (Join-Path $Root "Windows\windows-terminal\settings.json"),
  (Join-Path $Root "Windows\settings.json")
)
$wtSrc = $wtCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
$wtDest = Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if ($wtSrc -and (Ask-YesNo "Install Windows Terminal settings.json?" $true)) {
  Backup-Target $wtDest "wt-settings.json"
  Run-Cmd "Copy $wtSrc -> $wtDest" {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $wtDest) | Out-Null
    Copy-Item -Path $wtSrc -Destination $wtDest -Force
  }
  Write-Host "Installed Windows Terminal settings.json"
}

# cava, PowerShell configs + fastfetch, optional Oh My Posh, other (all asked)
Copy-RepoDir @("Windows\cava", "windows\cava") (Join-Path $env:USERPROFILE ".config\cava") "cava" $false

$psProfileDest = Split-Path -Parent $PROFILE
Copy-RepoDir @(
  "Windows\powershell", "windows\powershell",
  "Windows\PowerShell", "Windows\pwsh"
) $psProfileDest "PowerShell" $false

if (Ask-YesNo "Add fastfetch startup hook to PowerShell profile?" $true) {
  $ffLine = "if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }"
  Run-Cmd "Append fastfetch hook to $PROFILE" {
    New-Item -ItemType Directory -Force -Path $psProfileDest | Out-Null
    if (-not (Test-Path $PROFILE) -or -not (Select-String -Path $PROFILE -Pattern "fastfetch" -Quiet)) {
      Add-Content -Path $PROFILE -Value "`n$ffLine"
    }
  }
  Write-Host "Wired fastfetch into PowerShell profile"
}

if (Ask-YesNo "Install optional Oh My Posh (via winget)?" $false) {
  Install-WingetPkg "JanDeDobbeleer.OhMyPosh" "Oh My Posh"
  $ompLine = "if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { oh-my-posh init pwsh | Invoke-Expression }"
  Run-Cmd "Append Oh My Posh init to $PROFILE" {
    if (-not (Test-Path $PROFILE) -or -not (Select-String -Path $PROFILE -Pattern "oh-my-posh" -Quiet)) {
      Add-Content -Path $PROFILE -Value "`n$ompLine"
    }
  }
  Write-Host "Wired Oh My Posh into PowerShell profile"
}

Copy-RepoDir @("Windows\other", "windows\other", "Windows\extras") (Join-Path $env:USERPROFILE ".config\best-setup-other") "other" $false

$credits = Join-Path $Root "credits.md"
if ((Test-Path $credits) -and (Ask-YesNo "Show credits.md?" $false)) {
  Write-Host "---"
  Get-Content $credits
  Write-Host "---"
}

Write-Host "Windows setup complete! Backups (if any): $BackupRoot"
