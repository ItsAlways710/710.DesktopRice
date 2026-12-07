# Windows' own accent colour (Start, the taskbar, Quick Settings, Settings, title bars and window
# borders) and its dark / light app mode. Ported from winarchy's Set-WinarchyWindowsAppearance /
# Send-WinarchyColorSetChange; where Windows keeps its accent, why Accent color goes to Manual, and
# the shell's nudge: tools\lib\windows-accent.ps1 (winarchy 9c64a26, b05ba00).
@{
    Id    = 'windows'
    Label = 'Windows accent'
    Order = 70
    About = 'Windows accent colour and app mode (registry, applied live)'
    Properties = [ordered]@{
        accent = @{ Label = 'Accent'; Default = 'accent' }
    }
    Apply = {
        param($Values, $Theme, $Context)
        . (Join-Path (Get-PaletteRoot) 'tools\lib\windows-accent.ps1')
        $personalize = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        $dwm = 'HKCU:\SOFTWARE\Microsoft\Windows\DWM'
        # What these were before we ever touched them -- uninstall's Restore-WindowsAccent
        # (tools\lib\windows-accent.ps1) puts them back. Each written once in the life of the
        # install: 'windows-accent' at its first theme run, 'windows-accent-system' (Windows' own
        # accent and Automatic / Manual) at its first one from 2026-12-07 on.
        Save-PaletteOriginalStateOnce -Label 'windows-accent' -Data @{
            Personalize_AppsUseLightTheme    = Get-PaletteRegValueSnapshot -Path $personalize -Name 'AppsUseLightTheme'
            Personalize_SystemUsesLightTheme = Get-PaletteRegValueSnapshot -Path $personalize -Name 'SystemUsesLightTheme'
            Personalize_ColorPrevalence      = Get-PaletteRegValueSnapshot -Path $personalize -Name 'ColorPrevalence'
            Dwm_ColorPrevalence              = Get-PaletteRegValueSnapshot -Path $dwm -Name 'ColorPrevalence'
            Dwm_AccentColor                  = Get-PaletteRegValueSnapshot -Path $dwm -Name 'AccentColor'
            Dwm_ColorizationColor            = Get-PaletteRegValueSnapshot -Path $dwm -Name 'ColorizationColor'
        }
        $system = [ordered]@{}
        foreach ($v in Get-WindowsAccentSystemValues) { $system[$v.Key] = Get-PaletteRegValueSnapshot -Path $v.Path -Name $v.Name }
        Save-PaletteOriginalStateOnce -Label 'windows-accent-system' -Data $system
        $light = if ($Theme.AppDark) { 0 } else { 1 }
        Set-ItemProperty -Path $personalize -Name 'AppsUseLightTheme' -Value $light -Type DWord
        Set-ItemProperty -Path $personalize -Name 'SystemUsesLightTheme' -Value $light -Type DWord
        Set-ItemProperty -Path $personalize -Name 'ColorPrevalence' -Value 1 -Type DWord
        Set-ItemProperty -Path $dwm -Name 'ColorPrevalence' -Value 1 -Type DWord
        $note = Set-WindowsAccent -Hex $Values.accent
        Send-PaletteSettingChange
        @{ Status = 'ok'; Message = "Windows accent ($($Values.accent))$(if (-not $Theme.AppDark) { ', light mode' })$note" }
    }
}
