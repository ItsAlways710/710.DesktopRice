#Requires -Version 7.0
<#
.SYNOPSIS
  Windows' accent colour and the palette (tools\palette\targets\windows.ps1): where Windows keeps
  its accent, the shades Start and the taskbar draw from, the reload that makes the shell let go of
  the accent it's holding (Set-WindowsAccent), and what uninstall puts back (Restore-WindowsAccent,
  Undo-WindowsAccent). The target dot-sources this file; tools\lib\activation.ps1 loads it for
  uninstall. Only functions.

.DESCRIPTION
  Windows keeps its accent under Explorer\Accent: AccentPalette (eight colours -- three lighter,
  the accent, three darker, and one Windows always writes the same), which Start, the taskbar,
  Quick Settings and Settings draw from, with AccentColorMenu and StartColorMenu beside it. DWM's
  AccentColor and ColorizationColor (title bars, window borders) are copies, and Windows writes its
  own accent back over them: on the Dell (2026-12-07) the palette's #3F2687, written 12-02, read
  #361461 again -- Windows' own -- with no theme run in between. Writing only those two is all the
  rice ever did, so Windows' surfaces wore Windows' colour, never the palette's. Now the palette's
  accent goes everywhere Windows keeps one.

  Accent color: Automatic (HKCU\Control Panel\Desktop's AutoColorization = 1) has Windows pick its
  own from every new wallpaper and write it over all of the above, so it goes to Manual (0) first.

  The shell holds on to the accent it read: without a nudge, Quick Settings keeps the old one until
  the next sign-in. The nudge is uxtheme.dll's SetUserColorPreference, ordinal 122 and undocumented
  -- winarchy calls it (b05ba00), and so does m417z's Windows 10 Color Control. Where Windows keeps
  what, and the shades below: winarchy 9c64a26 and b05ba00 (Get-WinarchyAccentPalette).

  An Electron app (Claude Desktop) paints its own window's border and caption from AccentColor
  (Electron 36.7 / 37.2 on, DWMWA_BORDER_COLOR -- over komorebi's), and reads it again only when
  DWM announces that its colorization changed (WM_DWMCOLORIZATIONCOLORCHANGED, to every top-level
  window). The registry and the shell's nudge never make DWM announce one -- on the Dell (12-07)
  Claude's edge kept its old purple through every wallpaper change -- so DWM is handed the colour
  itself too: dwmapi.dll's DwmGetColorizationParameters / DwmSetColorizationParameters, ordinals 127
  and 131 and undocumented, the way m417z's Color Control sets the window colour. DWM keeps that
  colour as 0xAARRGGBB, alpha 0xC4 (the Dell's own ColorizationColor, 0x00361461, is #361461 --
  AccentColor's 0xFF611436): the rice wrote it in AccentColor's byte order until 12-07, as winarchy
  still does.
#>

function Get-WindowsAccentSystemValues {
    <# The values Windows keeps its own accent in, besides DWM's copies: what the target writes and
       snapshots (the 'windows-accent-system' snapshot's keys) and uninstall puts back, in the order
       they go back. Automatic / Manual last: Automatic goes back on only once Windows' own accent is
       back where it reads it. #>
    $accent = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    @(
        [pscustomobject]@{ Key = 'Accent_AccentPalette';     Path = $accent; Name = 'AccentPalette' }
        [pscustomobject]@{ Key = 'Accent_AccentColorMenu';   Path = $accent; Name = 'AccentColorMenu' }
        [pscustomobject]@{ Key = 'Accent_StartColorMenu';    Path = $accent; Name = 'StartColorMenu' }
        [pscustomobject]@{ Key = 'Dwm_ColorizationAfterglow'; Path = 'HKCU:\SOFTWARE\Microsoft\Windows\DWM'; Name = 'ColorizationAfterglow' }
        [pscustomobject]@{ Key = 'Desktop_AutoColorization'; Path = 'HKCU:\Control Panel\Desktop'; Name = 'AutoColorization' }
    )
}

function ConvertTo-WindowsAccentDword {
    <# '#rrggbb' -> the DWORD Windows keeps a colour in, 0xAABBGGRR with alpha full: a negative Int32
       on purpose, since -Type DWord takes its bits as they are. #>
    param([Parameter(Mandatory)][string]$Hex)
    $r = [Convert]::ToInt32($Hex.Substring(1, 2), 16)
    $g = [Convert]::ToInt32($Hex.Substring(3, 2), 16)
    $b = [Convert]::ToInt32($Hex.Substring(5, 2), 16)
    (0xFF -shl 24) -bor ($b -shl 16) -bor ($g -shl 8) -bor $r
}

function ConvertTo-WindowsColorizationDword {
    <# '#rrggbb' -> DWM's own colorization DWORD, 0xAARRGGBB with the alpha Windows writes, 0xC4
       (m417z's SetDwmColorizationColor): a negative Int32 too. #>
    param([Parameter(Mandatory)][string]$Hex)
    $r = [Convert]::ToInt32($Hex.Substring(1, 2), 16)
    $g = [Convert]::ToInt32($Hex.Substring(3, 2), 16)
    $b = [Convert]::ToInt32($Hex.Substring(5, 2), 16)
    (0xC4 -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
}

function ConvertTo-WindowsDwordInt32 {
    # A DWORD as a snapshot keeps it (read back as a UInt32, then a JSON number) -> the Int32 with
    # the same bits, the way the calls below take it.
    param([Parameter(Mandatory)]$Value)
    $v = [int64]$Value
    if ($v -gt [int]::MaxValue) { $v -= 4294967296 }
    [int]$v
}

function Get-WindowsAccentShades {
    <# AccentPalette's 32 bytes for '#rrggbb' (winarchy's Get-WinarchyAccentPalette, as it is): seven
       RGBA colours -- 75, 50 and 13 % of the way to white, the accent, 20, 46 and 77 % of the way to
       black -- then the colour Windows always writes in the eighth slot. #>
    param([Parameter(Mandatory)][string]$Hex)
    $bytes = foreach ($f in 0.75, 0.5, 0.13, 0.0, -0.2, -0.46, -0.77) {
        $toward = if ($f -ge 0) { 255 } else { 0 }
        foreach ($i in 1, 3, 5) {
            $c = [Convert]::ToInt32($Hex.Substring($i, 2), 16)
            [byte][int][Math]::Round($c + ($toward - $c) * [Math]::Abs($f))
        }
        [byte]0
    }
    [byte[]]($bytes + @([byte]0x88, [byte]0x17, [byte]0x98, [byte]0x00))
}

function Update-WindowsShellAccent {
    <# Has the shell let go of the accent it's holding and take this one (uxtheme.dll's
       SetUserColorPreference, ordinal 122: undocumented, see the header). '' when it took, else
       why not -- the registry is right either way, so the worst case is the old colour in Quick
       Settings until the next sign-in. #>
    param([Parameter(Mandatory)][int]$Abgr)
    try {
        if (-not ('TenSeven.Native.UxColor' -as [type])) {
            Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace TenSeven.Native {
    [StructLayout(LayoutKind.Sequential)] public struct UxColorPref { public int Start; public int Accent; }
    public static class UxColor {
        [DllImport("uxtheme.dll", EntryPoint = "#122")] public static extern int SetUserColorPreference(ref UxColorPref pref, bool forceCommit);
    }
}
'@
        }
        $pref = [TenSeven.Native.UxColorPref]::new()
        $pref.Start = $Abgr
        $pref.Accent = $Abgr
        $hr = [TenSeven.Native.UxColor]::SetUserColorPreference([ref]$pref, $true)
        if ($hr -lt 0) { return ('SetUserColorPreference failed, 0x{0:X8}' -f $hr) }   # an HRESULT: only a negative one failed
        ''
    } catch { $_.Exception.GetBaseException().Message }
}

function Update-WindowsDwmColorization {
    <# Hands DWM its colorization colour itself (dwmapi.dll's DwmGetColorizationParameters and
       DwmSetColorizationParameters, ordinals 127 and 131: undocumented, see the header), so it tells
       every top-level window -- the only news an Electron app reads its accent again on. Its other
       parameters stay as DWM has them. '' when it took, else why not: then an app that paints its
       own border keeps the old accent until it restarts. #>
    param([Parameter(Mandatory)][int]$Argb, [int]$Afterglow = $Argb)
    try {
        if (-not ('TenSeven.Native.DwmColor' -as [type])) {
            Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace TenSeven.Native {
    [StructLayout(LayoutKind.Sequential)] public struct DwmColorParams {
        public int Color; public int Afterglow; public int ColorBalance; public int AfterglowBalance;
        public int BlurBalance; public int GlassReflectionIntensity; public int OpaqueBlend;
    }
    public static class DwmColor {
        [DllImport("dwmapi.dll", EntryPoint = "#127")] public static extern int GetParams(out DwmColorParams p);
        [DllImport("dwmapi.dll", EntryPoint = "#131")] public static extern int SetParams(ref DwmColorParams p, uint unknown);
    }
}
'@
        }
        $p = [TenSeven.Native.DwmColorParams]::new()
        $hr = [TenSeven.Native.DwmColor]::GetParams([ref]$p)
        if ($hr -lt 0) { return ('DwmGetColorizationParameters failed, 0x{0:X8}' -f $hr) }
        $p.Color = $Argb
        $p.Afterglow = $Afterglow
        $hr = [TenSeven.Native.DwmColor]::SetParams([ref]$p, 0)
        if ($hr -lt 0) { return ('DwmSetColorizationParameters failed, 0x{0:X8}' -f $hr) }
        ''
    } catch { $_.Exception.GetBaseException().Message }
}

function Set-WindowsAccent {
    <# The palette's accent everywhere Windows keeps one (see the header), Accent color on Manual
       first. -> '' or a note for the target's line (a nudge that didn't take). #>
    param([Parameter(Mandatory)][string]$Hex)
    # Manual first: on Automatic, Windows picks its own accent from each new wallpaper and writes
    # it over everything below.
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'AutoColorization' -Value 0 -Type DWord
    $abgr = ConvertTo-WindowsAccentDword -Hex $Hex
    $accent = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    if (-not (Test-Path -LiteralPath $accent)) { $null = New-Item -Path $accent -Force }
    Set-ItemProperty -Path $accent -Name 'AccentPalette' -Value (Get-WindowsAccentShades -Hex $Hex) -Type Binary
    Set-ItemProperty -Path $accent -Name 'AccentColorMenu' -Value $abgr -Type DWord
    Set-ItemProperty -Path $accent -Name 'StartColorMenu' -Value $abgr -Type DWord
    $dwm = 'HKCU:\SOFTWARE\Microsoft\Windows\DWM'
    $argb = ConvertTo-WindowsColorizationDword -Hex $Hex
    Set-ItemProperty -Path $dwm -Name 'AccentColor' -Value $abgr -Type DWord
    Set-ItemProperty -Path $dwm -Name 'ColorizationColor' -Value $argb -Type DWord
    # Last, with every value above in place: an app that hears DWM's news reads AccentColor then.
    $notes = @(
        $why = Update-WindowsShellAccent -Abgr $abgr
        if ($why) { "Quick Settings may keep the old accent until you sign in again ($why)" }
        $why = Update-WindowsDwmColorization -Argb $argb
        if ($why) { "an app that paints its own border (Claude Desktop) may keep the old accent until it restarts ($why)" }
    )
    if ($notes.Count) { ' -- ' + ($notes -join '; ') } else { '' }
}

# --- uninstall ----------------------------------------------------------------------------------
function Restore-WindowsAccent {
    <# Puts back what the Windows accent target changed: its 'windows-accent' snapshot (light / dark,
       the accent on Start, the taskbar and title bars, DWM's copies -- taken at its first run) and
       its 'windows-accent-system' one (Windows' own accent and Automatic / Manual -- taken at its
       first run from 2026-12-07 on, so an older install takes it at the re-theme its update
       brings). The shell and DWM take the colours that are back. $false when the target never ran
       here -- a safe no-op. #>
    $snap = Get-OriginalState -Label 'windows-accent'
    $sys = Get-OriginalState -Label 'windows-accent-system'
    if (-not $snap -and -not $sys) { return $false }
    $putBack = {
        if ($snap) {
            $personalize = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize'
            $dwm = 'HKCU:\SOFTWARE\Microsoft\Windows\DWM'
            Set-RegValueFromSnapshot -Path $personalize -Name 'AppsUseLightTheme' -Snapshot $snap.Personalize_AppsUseLightTheme
            Set-RegValueFromSnapshot -Path $personalize -Name 'SystemUsesLightTheme' -Snapshot $snap.Personalize_SystemUsesLightTheme
            Set-RegValueFromSnapshot -Path $personalize -Name 'ColorPrevalence' -Snapshot $snap.Personalize_ColorPrevalence
            Set-RegValueFromSnapshot -Path $dwm -Name 'ColorPrevalence' -Snapshot $snap.Dwm_ColorPrevalence
            Set-RegValueFromSnapshot -Path $dwm -Name 'AccentColor' -Snapshot $snap.Dwm_AccentColor
            Set-RegValueFromSnapshot -Path $dwm -Name 'ColorizationColor' -Snapshot $snap.Dwm_ColorizationColor
        }
        if ($sys) {
            foreach ($val in Get-WindowsAccentSystemValues) {
                if ($sys.Contains($val.Key)) { Set-RegValueFromSnapshot -Path $val.Path -Name $val.Name -Snapshot $sys[$val.Key] }
            }
        }
    }
    & $putBack
    # Then the nudges, with what's back: the shell takes its accent again, and DWM its colour and
    # tells every window (an Electron app reads AccentColor then). Whatever the undocumented calls
    # write themselves, everything goes back once more after them, so it ends exactly as it was.
    $menu = if ($sys) { $sys['Accent_AccentColorMenu'] }
    if ($menu -and $menu.Existed) { $null = Update-WindowsShellAccent -Abgr (ConvertTo-WindowsDwordInt32 $menu.Value) }
    $colz = if ($snap) { $snap['Dwm_ColorizationColor'] }
    if ($colz -and $colz.Existed) {
        $glow = if ($sys) { $sys['Dwm_ColorizationAfterglow'] }
        $argb = ConvertTo-WindowsDwordInt32 $colz.Value
        $null = Update-WindowsDwmColorization -Argb $argb -Afterglow $(if ($glow -and $glow.Existed) { ConvertTo-WindowsDwordInt32 $glow.Value } else { $argb })
    }
    & $putBack
    Send-SettingChangeBroadcast
    Remove-OriginalState -Label 'windows-accent'
    Remove-OriginalState -Label 'windows-accent-system'
    return $true
}

function Undo-WindowsAccent {
    # uninstall, section 3: the accent colour and light / dark settings as they were (Restore-WindowsAccent),
    # and a line saying how that went.
    if (Restore-WindowsAccent) { Step-Ok 'Windows accent color, its Automatic / Manual setting and light/dark mode restored' }
    else { Step-Info 'tools\apply-wallust-outputs.ps1 never actually ran on this machine -- nothing to restore.' }
}
