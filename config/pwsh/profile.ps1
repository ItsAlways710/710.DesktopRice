# managed profile for 710.DesktopRice (PowerShell 7).
# DO NOT hand-edit: user customization goes in user.ps1 (same folder, gitignored), which
# is dot-sourced last and can redefine anything here.
# Every init is behind a guard: no binary means no error, just a skipped piece. This file
# must NEVER throw -- a broken $PROFILE blocks every new shell.
#
# Ported from winarchy's config/pwsh/profile.ps1 @ 4574fc7 (tag v1.4.0), essentially as-is
# -- see claude/winarchy-decoupling-plan.md for what changed (paths only: this repo's own
# state\pwsh-init cache dir and starship.toml, both relative to this file same as upstream).

if ($env:NO_COLOR -eq '') {
    Remove-Item env:NO_COLOR -ErrorAction SilentlyContinue
    if ($PSStyle.OutputRendering -eq 'PlainText') { $PSStyle.OutputRendering = 'Host' }
}

# --- PSReadLine: fish-style predictions -------------------------------------------
if (Get-Module PSReadLine) {
    try {
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin -PredictionViewStyle ListView -ErrorAction Stop
    }
    catch {
        try { Set-PSReadLineOption -PredictionSource History } catch { }
    }
    try {
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
    }
    catch { }
}

# --- Finding the tools ----------------------------------------------------------------
# Is <name>.exe in a PATH folder? A file check per folder costs next to nothing; Get-Command walks
# PATH and PATHEXT through PowerShell's command discovery, tens of ms a call (winarchy ffce8d9).
# Returns the first one's full path, or $null.
$script:710PathDirs = $env:PATH -split ';'
function script:Find-710Exe([string]$Name) {
    foreach ($dir in $script:710PathDirs) {
        if ($dir -and [System.IO.File]::Exists(($exe = [System.IO.Path]::Combine($dir, "$Name.exe")))) { return $exe }
    }
    return $null
}

# --- Modern aliases: eza / bat -----------------------------------------------------
if (Find-710Exe eza) {
    function ls { eza --group-directories-first --icons @args }
    function ll { eza -l --group-directories-first --icons --git @args }
    function la { eza -la --group-directories-first --icons --git @args }
    function lt { eza --tree --level=2 --icons @args }
}
if (Find-710Exe bat) {
    Set-Alias -Name cat -Value bat -Option AllScope -Force
}

# zoxide/starship init scripts depend only on the tool's build: they're cached in
# state\pwsh-init\, so a new shell dot-sources a file instead of starting the tool, and a cache
# is used as it is, with no look for the tool first (winarchy ffce8d9). Beside each cache,
# <tool>.exe.txt names the exe it came from and that file's write time (through a winget link,
# the real file's); a different time, or the exe gone, rebuilds the cache in the next shell --
# winget upgrade --all updates both tools outside 710's own update (ours, 2026-12-01). Returns the
# cached script's path -- caller must dot-source it in the profile's own scope (calling it from
# inside a function would lose the init's definitions).
function script:Get-710ExeTime([string]$Exe) {
    $file = [System.IO.FileInfo]::new($Exe)
    $real = $file.ResolveLinkTarget($true)    # $null when it isn't a link
    if ($real) { $file = $real }
    if (-not $file.Exists) { return $null }
    return $file.LastWriteTimeUtc.Ticks
}
function script:Get-ToolInit {
    param([string]$Tool, [string[]]$InitArgs)
    try {
        $cacheDir = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..\..\state\pwsh-init'))
        $cache = [System.IO.Path]::Combine($cacheDir, "$Tool.ps1")
        $stamp = [System.IO.Path]::Combine($cacheDir, "$Tool.exe.txt")
        if ([System.IO.File]::Exists($cache) -and [System.IO.File]::Exists($stamp)) {
            $was = [System.IO.File]::ReadAllText($stamp).Trim() -split '\|', 2
            if ($was.Count -eq 2 -and [System.IO.File]::Exists($was[0]) -and "$(Get-710ExeTime $was[0])" -eq $was[1]) {
                return $cache
            }
        }
        $exe = Find-710Exe $Tool
        if (-not $exe) { return $null }
        $init = & $exe @InitArgs
        if ($LASTEXITCODE -or -not $init) { return $null }    # a failed init isn't cached
        $null = [System.IO.Directory]::CreateDirectory($cacheDir)
        Set-Content -Path $cache -Value $init -Encoding utf8NoBOM -ErrorAction Stop
        [System.IO.File]::WriteAllText($stamp, "$exe|$(Get-710ExeTime $exe)")
        return $cache
    }
    catch { return $null }
}

# --- zoxide: smart cd (z / zi) ------------------------------------------------------
$710Init = Get-ToolInit -Tool zoxide -InitArgs @('init', 'powershell')
if ($710Init) { try { . $710Init } catch { } }

# --- PSFzf: Ctrl+R fuzzy history, Ctrl+T files --------------------------------------
# Lazy: importing PSFzf costs ~300ms, so it's deferred to the first Ctrl+R/Ctrl+T.
if (Find-710Exe fzf) {
    try {
        Set-PSReadLineKeyHandler -Key 'Ctrl+r' -ScriptBlock {
            if (-not (Get-Module PSFzf)) { Import-Module PSFzf -ErrorAction Stop }
            Invoke-FzfPsReadlineHandlerHistory
        }
        Set-PSReadLineKeyHandler -Key 'Ctrl+t' -ScriptBlock {
            if (-not (Get-Module PSFzf)) { Import-Module PSFzf -ErrorAction Stop }
            Invoke-FzfPsReadlineHandlerProvider
        }
    }
    catch { }
}

# --- starship: themed prompt (last, so nothing else overrides it) -------------------
# starship.toml is wallust-generated (see config/wallust/wallust.toml's [templates] and
# tools/apply-wallust-outputs.ps1) -- absent until wallust has run at least once, in which
# case starship just falls back to its own built-in defaults. Same "safe to be missing"
# posture as config/komorebi/display-index.local.json elsewhere in this repo.
$env:STARSHIP_CONFIG = Join-Path $PSScriptRoot 'starship.toml'
$710Init = Get-ToolInit -Tool starship -InitArgs @('init', 'powershell', '--print-full-init')
if ($710Init) { try { . $710Init } catch { } }

# --- User override (can redefine everything above) -----------------------------------
$710UserProfile = Join-Path $PSScriptRoot 'user.ps1'
if ([System.IO.File]::Exists($710UserProfile)) {
    try { . $710UserProfile } catch { Write-Warning "710.DesktopRice user.ps1: $($_.Exception.Message)" }
}
