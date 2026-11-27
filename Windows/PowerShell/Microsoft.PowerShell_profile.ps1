# Terminal Session & PC System Uptime (prompt-free, rep-safe)
if (-not $Global:SessionStartTime) { $Global:SessionStartTime = Get-Date }
$Global:LastBootTime = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime

function Update-PoshTimers {
    $now = Get-Date
    $sess = $now - $Global:SessionStartTime
    if ($sess.TotalHours -ge 1) {
        $env:WT_UPTIME = "{0}h {1}m" -f [math]::Floor($sess.TotalHours), $sess.Minutes
    } elseif ($sess.TotalMinutes -ge 1) {
        $env:WT_UPTIME = "{0}m {1}s" -f $sess.Minutes, $sess.Seconds
    } else {
        $env:WT_UPTIME = "{0}s" -f $sess.Seconds
    }

    $sys = $now - $Global:LastBootTime
    if ($sys.TotalDays -ge 1) {
        $env:PC_UPTIME = "{0}d {1}h" -f [math]::Floor($sys.TotalDays), $sys.Hours
    } elseif ($sys.TotalHours -ge 1) {
        $env:PC_UPTIME = "{0}h {1}m" -f [math]::Floor($sys.TotalHours), $sys.Minutes
    } else {
        $env:PC_UPTIME = "{0}m" -f $sys.Minutes
    }

    if ($sys.TotalDays -ge 7) { $env:PC_UPTIME_WARN = "high" }
    elseif ($sys.TotalDays -ge 3) { $env:PC_UPTIME_WARN = "med" }
    else { $env:PC_UPTIME_WARN = "low" }
}

Update-PoshTimers
Unregister-Event -SourceIdentifier "PoshUptime" -ErrorAction SilentlyContinue
Register-EngineEvent -SourceIdentifier "PoshUptime" -Forward -ErrorAction SilentlyContinue | Out-Null
Get-EventSubscriber | Where-Object { $_.SourceIdentifier -eq "PowerShell.OnIdle" } | Unregister-Event -ErrorAction SilentlyContinue
Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -SupportEvent -Action { Update-PoshTimers } | Out-Null
function Get-OsAge {
    $installDate = (Get-CimInstance Win32_OperatingSystem).InstallDate
    $days = ((Get-Date) - $installDate).Days
    "$days days"
}
$esc = [char]27
$fill = "$esc[48;2;0;180;255m"
$track = "$esc[48;2;45;45;45m"
$reset = "$esc[0m"
$space = " "

$banner = @(
    " ___   ___  _ _ _  ___  ___  ___  _ _  ___  _    _   "
    "| _ \ / _ \| | | || __|| _ \/ __|| | || __|| |  | |  "
    "|  _/| (_) | | | || _| |   /\__ \|   || _| | |_ | |_ "
    "|_|   \___/ \___/ |___||_|_\|___/|_||_||___||___||___|"
)

Clear-Host
[Console]::CursorVisible = $false

try {
    $w = [Console]::WindowWidth
    $h = [Console]::WindowHeight
    $top = [math]::Max(0, [math]::Floor(($h - 6) / 2))
    $left = [math]::Max(0, [math]::Floor(($w - $banner[0].Length) / 2))

    for ($i = 0; $i -lt $banner.Count; $i++) {
        [Console]::SetCursorPosition($left, $top + $i)
        Write-Host $banner[$i] -ForegroundColor Cyan
    }

    $barWidth = 40
    $barX = [math]::Max(0, [math]::Floor(($w - ($barWidth + 10)) / 2))
    $barY = $top + $banner.Count + 1

    for ($i = 0; $i -le $barWidth; $i += 2) {
        $pct = [math]::Round(($i / $barWidth) * 100)
        $bar = "$fill$($space * $i)$track$($space * ($barWidth - $i))$reset"
        [Console]::SetCursorPosition($barX, $barY)
        Write-Host "$bar $("{0,3}" -f $pct)%" -NoNewline -ForegroundColor Gray
        Start-Sleep -Milliseconds 10
    }

    Start-Sleep -Milliseconds 200
}
finally {
    [Console]::CursorVisible = $true
}

function clf {
    Clear-Host
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
        fastfetch -c "$HOME/.config/fastfetch/config.jsonc"
    }
}

function rep { . $PROFILE }
function edp { notepad $PROFILE }
function touch([string[]]$Path) { foreach ($p in $Path) { New-Item -ItemType File -Path $p -Force | Out-Null } }
function mkdir([string[]]$Path) { New-Item -ItemType Directory -Path $Path -Force | Out-Null }
clf
oh-my-posh init pwsh --config "C:\Users\user\catppuccin-custom.omp.json" | Invoke-Expression


function Set-PoshContext {
    $env:POSH_CPU = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average)
}
if (-not $Global:CpuCounter) {
    $Global:CpuCounter = New-Object System.Diagnostics.PerformanceCounter("Processor", "% Processor Time", "_Total")
    $null = $Global:CpuCounter.NextValue()
    Start-Sleep -Milliseconds 150
    $env:POSH_CPU = [math]::Round($Global:CpuCounter.NextValue())
}
