; Part of 710.ahk: Power / system menu -- SUPER+Esc.
; config\ahk\710.ahk #Includes it in place -- not a script to run on its own.
#Requires AutoHotkey v2.0

; ============================================================================
; Power / system menu
; ============================================================================
; Real reboot/shutdown/sleep/lock actions, ported from winarchy's
; WinarchySysItems()/action functions -- rendered through the wallust-themed
; palette instead of a plain Settings-page link. The list is built at every open
; (SysMenuItems), so it only offers what works on this PC now: Screensaver with
; one set and Hibernate with hibernation on (winarchy ea2d18b), Sleep when the
; PC can sleep (ours, CanSleep).
ScreensaverPath() {
    try {
        scr := RegRead('HKCU\Control Panel\Desktop', 'SCRNSAVE.EXE')
        if FileExist(scr)
            return scr
    }
    return ''
}
LaunchScreensaver() {
    if (scr := ScreensaverPath())
        Run('"' scr '" /s')
}
LockWorkstation() {
    Run('rundll32.exe user32.dll,LockWorkStation', , 'Hide')
}
; Sleep calls SetSuspendState itself (winarchy 7503ebd): rundll32 can't pass its three
; arguments, so with hibernation on, the old `rundll32 powrprof.dll,SetSuspendState 0,1,0`
; hibernated (the Dell, 2026-12-01). FALSE, FALSE, FALSE: sleep, not hibernate; the second
; does nothing; wake events stay on.
SleepSystem() {
    EnableShutdownPrivilege()
    DllCall('powrprof\SetSuspendState', 'char', 0, 'char', 0, 'char', 0)
}
; Whether SleepSystem can work here: S1, S2 or S3 (GetPwrCapabilities, Microsoft's replacement
; for IsPwrSuspendAllowed). A Modern Standby PC has none of them, and SetSuspendState isn't the
; way into its sleep (Microsoft's docs: it starts when the screen turns off), so no Sleep there
; (his call, 2026-12-02; to revisit if LIVELY turns out to be one).
CanSleep() {
    caps := PowerCaps()
    return NumGet(caps, 3, 'uchar') || NumGet(caps, 4, 'uchar') || NumGet(caps, 5, 'uchar')   ; SystemS1-S3
}
; SYSTEM_POWER_CAPABILITIES (76 bytes; all zero if GetPwrCapabilities fails).
PowerCaps() {
    caps := Buffer(76, 0)
    DllCall('powrprof\GetPwrCapabilities', 'ptr', caps, 'uchar')
    return caps
}
HibernateSystem() {
    Run('shutdown.exe /h', , 'Hide')
}
SignOutSystem() {
    Run('shutdown.exe /l', , 'Hide')
}
RestartSystem() {
    PowerOff(0x4, '/r')                            ; SHUTDOWN_RESTART
}
ShutdownSystem() {
    fast := FastStartupOn()
    PowerOff(0x8 | (fast ? 0x200 : 0), fast ? '/s /hybrid' : '/s')   ; SHUTDOWN_POWEROFF; SHUTDOWN_HYBRID with Fast Startup on
}
; Shut down follows Windows' own "Turn on fast startup" (Power Options > Choose what the power
; buttons do), as the Start menu's does (his call, 2026-12-02): HiberbootEnabled 1, and the
; hibernation file it needs there (SYSTEM_POWER_CAPABILITIES' HiberFilePresent, byte 8). Otherwise
; a full shutdown, as shutdown.exe /s always did.
FastStartupOn() {
    try return RegRead('HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power', 'HiberbootEnabled') = 1
        && NumGet(PowerCaps(), 8, 'uchar') != 0
    return false                                   ; no HiberbootEnabled: off
}
; Restart and Shut down go the way the Start menu's do (winarchy 34e93f8, reshaped):
; InitiateShutdownW with SHUTDOWN_ARSO (0x2000) -- where Windows' sign-in options allow it,
; it signs you back in and locks at the next start, so startup apps load before you unlock --
; and SHUTDOWN_RESTARTAPPS (0x80) only when "Automatically save my restartable apps" is on
; (Winlogon's RestartApps). A planned shutdown, reason Other (0x80000000). Refused with another
; user signed in (1191) or a shutdown already pending (1190): a toast says so -- shutdown.exe
; would fail the same way, silently. Any other refusal falls back to shutdown.exe.
PowerOff(flags, fallback) {
    flags |= 0x2000
    try {
        if RegRead('HKCU\Software\Microsoft\Windows NT\CurrentVersion\Winlogon', 'RestartApps') = 1
            flags |= 0x80
    }
    EnableShutdownPrivilege()
    code := DllCall('advapi32\InitiateShutdownW', 'ptr', 0, 'ptr', 0, 'uint', 0, 'uint', flags, 'uint', 0x80000000, 'uint')
    if !code
        return
    if (code = 1190 || code = 1191)
        TrayTip('Windows refused: another user is signed in, or a shutdown is already pending', '710sRice')
    else
        Run('shutdown.exe ' fallback ' /t 0', , 'Hide')
}
; SeShutdownPrivilege, which InitiateShutdownW and SetSuspendState need switched on in the
; caller's token: a standard user has it, off (winarchy 34e93f8).
EnableShutdownPrivilege() {
    if !DllCall('advapi32\OpenProcessToken', 'ptr', DllCall('GetCurrentProcess', 'ptr'), 'uint', 0x28, 'ptr*', &token := 0)   ; ADJUST_PRIVILEGES | QUERY
        return false
    DllCall('advapi32\LookupPrivilegeValueW', 'ptr', 0, 'str', 'SeShutdownPrivilege', 'int64*', &luid := 0)
    privileges := Buffer(16, 0)                    ; TOKEN_PRIVILEGES: one LUID_AND_ATTRIBUTES
    NumPut('uint', 1, privileges, 0), NumPut('int64', luid, privileges, 4), NumPut('uint', 2, privileges, 12)   ; SE_PRIVILEGE_ENABLED
    enabled := DllCall('advapi32\AdjustTokenPrivileges', 'ptr', token, 'int', 0, 'ptr', privileges, 'uint', 0, 'ptr', 0, 'ptr', 0) && !A_LastError
    DllCall('CloseHandle', 'ptr', token)
    return enabled
}

SysMenuItems() {
    items := [{text: 'Settings...', action: (*) => Run('explorer.exe ms-settings:')}]
    if ScreensaverPath()
        items.Push({text: 'Screensaver', action: (*) => LaunchScreensaver()})
    items.Push({text: 'Lock', action: (*) => LockWorkstation()})
    if CanSleep()
        items.Push({text: 'Sleep', action: (*) => SleepSystem()})
    if DllCall('powrprof\IsPwrHibernateAllowed', 'uchar')
        items.Push({text: 'Hibernate', action: (*) => HibernateSystem()})
    items.Push({text: 'Sign out',  action: (*) => SignOutSystem()},
               {text: 'Restart',   action: (*) => RestartSystem()},
               {text: 'Shut down', action: (*) => ShutdownSystem()})
    return items
}

OpenSysMenu(*) {
    if !PalClosed('system')
        PalOpen('system', SysMenuItems(), 'System')
}

#Esc::OpenSysMenu()
