<#
.SYNOPSIS
  Is the desktop up yet? Test-DesktopReady says yes once explorer.exe is running and its taskbar
  exists. It's what the three sign-in launchers (scripts\Start-Komorebi.ps1, Start-Ahk.ps1 and
  Start-Yasb.ps1) wait for before they start anything. Windows PowerShell 5.1, like them:
  nothing PowerShell 7-only here. Dot-sourced. One type, one function.
#>

# Until 2026-12-12 each launcher waited for a foreground window instead (GetForegroundWindow
# non-zero, ported from winarchy's launchers @ 4574fc7), as its sign that the desktop had
# settled. Trouble is, a freshly signed-in desktop that nobody has clicked on has no foreground
# window at all -- not the desktop, not the taskbar, nothing -- and it stays that way until
# something takes focus. Godzilla and the Dell always had something that did, sooner or later.
# BFFS, starting less at sign-in, didn't: on 8 of its first 12 starts, 710.ahk's launcher sat
# out its whole 2-minute budget on a bare desktop, and komorebi's followed 3 seconds after
# (ahk-autostart.log / komorebi-autostart.log). So now the check asks about the shell itself:
# explorer.exe running AND its taskbar window (Shell_TrayWnd) there. The process turns up well
# before its shell windows do -- the same taskbar check as tools\lib\explorer.ps1's
# Test-ExplorerShell, learned the hard way on the Dell (2026-09-23).
#
# Tried and dropped the same day: also waiting until the input desktop was yours rather than
# the lock screen's. While Windows 11's lock screen picture shows, the input desktop is still
# yours -- only the PIN box moves it to Winlogon's -- so that wait caught a couple of seconds
# of PIN entry and nothing more (a probe across a lock, on BFFS). Starting behind the lock
# screen is fine anyway: in BFFS's lock test komorebi came up there on its first try, and you
# unlock to everything already running. A wait for the unlock would also run out komorebi's
# 5-minute budget behind a long lock (an update restart that signs you in by itself) and leave
# no tiling at all.
#
# komorebi's own refusal at an early start ("failed call to AllowSetForegroundWindow", what the
# old wait was guarding) does still turn up now and then -- once in BFFS's first three starts
# with this check. Start-Komorebi.ps1 already catches it and tries again 5 seconds later, and
# the second attempt came up: komorebi about 14 seconds late, on a desktop with nothing to tile
# yet. The bar and the hotkeys don't wait for komorebi.

if (-not ('Win710.DesktopReady' -as [type])) {
    Add-Type -Namespace Win710 -Name DesktopReady -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
static extern System.IntPtr FindWindow(string className, System.IntPtr windowName);

// The taskbar's window, whatever its title: IntPtr.Zero is NULL ("any title"). A string here
// would reach Windows as "" from PowerShell's $null, and match only an empty title.
public static bool TaskbarUp() {
    return FindWindow("Shell_TrayWnd", System.IntPtr.Zero) != System.IntPtr.Zero;
}
'@
}

function Test-DesktopReady {
    <# $true once there's a desktop to start the stack on: explorer.exe running and its taskbar
       up. A "no" means "not yet" -- the launchers poll this every half second, inside time
       budgets of their own. #>
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { return $false }
    [Win710.DesktopReady]::TaskbarUp()
}
