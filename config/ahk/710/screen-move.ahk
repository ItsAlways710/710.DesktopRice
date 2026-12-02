; Part of 710.ahk: Moving a window to another screen -- the move, then a retile that keeps every tile's size.
; config\ahk\710.ahk #Includes it in place -- not a script to run on its own.
#Requires AutoHotkey v2.0
#DllLoad ws2_32.dll                                ; Winsock stays loaded: a DllCall-loaded DLL is freed after the call, WSAStartup's state with it

; ============================================================================
; Moving a window to another screen
; ============================================================================
; A window moved to a screen with other scaling kept the wrong size until something laid that
; screen out again -- a click on it, or SUPER+Ctrl+T (his report, the Dell, 2026-12-01). komorebi
; 0.1.41 lays the screen out twice when a window lands on it, the second time "for DPI changes"
; (move_container_to_monitor), but both straight away; with Async window handling (base.json) the
; app's own resize for the new scaling lands after them, and the app's size wins.
; So every move to another screen goes through MoveToScreen -- SUPER+Shift+,/., SUPER+Ctrl+,/.,
; SUPER+Alt+Shift+,/. (a whole workspace), a SUPER+drag drop on another screen, and a new window
; LaunchOnCursorMonitor puts on the cursor's screen (SUPER+Return and the like): the komorebic
; command, then a retile 500 ms after the last move (a move inside the wait starts it again). Not `komorebic retile`: that's SUPER+Ctrl+T, which throws away every tile's
; resize on every screen (retile_all(false)). komorebi's own resize-keeping retile,
; RetileWithResizeDimensions, has no komorebic command, so it goes straight to komorebi's socket,
; the way komorebic sends everything (his call, 2026-12-02). It lays out the workspace on show on
; every screen; a window already in its place is left alone (Window::set_position) and focus stays
; where it is. komorebi paused: it ignores the message, as it ignores the move.
MoveToScreen(cmd) {
    Komorebic(cmd)
    SetTimer(RetileKeepSizes, -500)
}

RetileKeepSizes(after := 'a move to another screen') {
    if (err := KomorebiSend('{"type":"RetileWithResizeDimensions"}'))
        DisplayLogLine(after ': no retile -- ' err)
}

; One message to komorebi, sent the way komorebic sends it (komorebi-client's send_message, 0.1.41):
; connect to its socket, %LOCALAPPDATA%\komorebi\komorebi.sock (AF_UNIX; the path in UTF-8, as
; komorebi binds it), write the message's JSON, close; komorebi reads it to the end and acts on it.
; komorebi runs elevated, and its socket takes our connection as it takes komorebic's, which 710.ahk
; starts as itself. '' when the message went out, else what stopped it (a Winsock error number).
KomorebiSend(json) {
    static started := DllCall('ws2_32\WSAStartup', 'ushort', 0x0202, 'ptr', Buffer(408), 'int')   ; 0 = started
    if started
        return "Winsock wouldn't start (" started ')'
    s := DllCall('ws2_32\socket', 'int', 1, 'int', 1, 'int', 0, 'ptr')         ; AF_UNIX, SOCK_STREAM
    if (s = -1)                                                                     ; INVALID_SOCKET
        return 'no socket (' DllCall('ws2_32\WSAGetLastError', 'int') ')'
    try {
        addr := Buffer(110, 0)                                                      ; sockaddr_un: the family, then a 108-byte path
        NumPut('ushort', 1, addr)
        StrPut(EnvGet('LOCALAPPDATA') '\komorebi\komorebi.sock', addr.Ptr + 2, 107, 'UTF-8')
        if DllCall('ws2_32\connect', 'ptr', s, 'ptr', addr, 'int', addr.Size, 'int')
            return "komorebi isn't listening (" DllCall('ws2_32\WSAGetLastError', 'int') ')'
        msg := Buffer(StrPut(json, 'UTF-8'))
        n := StrPut(json, msg, 'UTF-8') - 1                                         ; the bytes, not the null after them
        if DllCall('ws2_32\send', 'ptr', s, 'ptr', msg, 'int', n, 'int', 0, 'int') != n
            return "the message didn't go out (" DllCall('ws2_32\WSAGetLastError', 'int') ')'
        return ''
    } finally
        DllCall('ws2_32\closesocket', 'ptr', s)
}
