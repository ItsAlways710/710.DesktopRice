# Map: what lives where

Read this before changing anything in the install / uninstall / doctor / repair / update side or in
710.ahk. It says which file owns each piece of 710sRice: its install step, what uninstall puts back,
doctor's checks for it, what repair and `710sRice update` do for it. Any change that moves code,
adds a module or adds a check updates this file in the same commit.

## Rules for changing the code

- **The big files only get smaller.** `config\ahk\710.ahk`, `tools\lib\activation.ps1`,
  `tools\lib\doctor.ps1`, `710sRice.ps1`, `install.ps1`, `uninstall.ps1`,
  and, when they're touched, `tools\palette-editor.ps1`, `tools\lib\palette.ps1`,
  `tools\components\flow.ps1`, `tools\compile-komorebi-rules.ps1` and `tools\reload-stack.ps1`. A
  big file grows only by the line that calls a new module, a comment fix, or a module call that got
  longer.
- **Touching code in a big file that belongs in a module moves it out, whole:** the piece's install
  part with its uninstall, doctor, repair and update parts. A comment-only fix can stay.
- **New work is born as a module**, with the doctor check (and its fix) that doctor and update need.
- **A module is the simplest thing that fits:** a component (`tools\components\<id>.ps1`, see its
  README) when the piece is an install step with an uninstall part and checks; a plain
  single-purpose script otherwise.
- **A change existing installs need ships as a doctor check with its fix**, never a migration
  script: repair, and so `710sRice update`, applies it.
- **The docs change with the code, in the same commit.** A change that alters what the README or
  a manual chapter in `docs/` says updates that text; one that alters what a picture in
  `docs/images/` shows retakes that picture. `docs/README.md` lists the chapters.

## How it runs

| Entry point | What it is | Loads |
|---|---|---|
| `710sRice.ps1` (`bin\710sRice.cmd` runs it) | The `710sRice` command: the verb table, help, the admin hand-off; each verb runs a script or a library function | `tools\lib\steps.ps1` and `console.ps1` always; `clone.ps1` for install's clone check, before UAC; per verb: `activation.ps1`, `doctor.ps1`, `repair.ps1`, `update.ps1`, `palette.ps1`, `switch.ps1`, `stack-commands.ps1`, `palette-commands.ps1`, `logs.ps1` |
| `boot.ps1` | The one-line install (`irm ... \| iex`, Windows PowerShell 5.1): git and PowerShell 7 if missing, the clone of the release branch -- the newest release; a repo with none yet is said plainly -- (`C:\710.DesktopRice` or `DESKTOPRICE_HOME`; one already there is used as it is), then `710sRice.ps1 install` | — |
| `install.ps1` | Install: its switches, the step order, the closing lines; each fixed step's body is in its module (`tools\steps\<step>.ps1`). It runs from a git clone only (`Test-RiceInstallClone`, `tools\lib\clone.ps1`), and the dispatcher asks the same before its UAC prompt | `clone.ps1` (its first line: the clone check), `steps.ps1` (and with it `components.ps1`), `activation.ps1` |
| `uninstall.ps1` | Uninstall: stop, revert, remove, in a fixed order | `activation.ps1` |
| `scripts\Start-All.ps1` / `Stop-All.ps1` | `710sRice start` / `stop` (and SUPER+Ctrl+R through 710.ahk) | `activation.ps1` |
| `scripts\Start-Komorebi.ps1`, `Start-Ahk.ps1`, `Start-Yasb.ps1` | What komorebi's and 710.ahk's tasks run (through `tools\lib\run-hidden.vbs`); `Start-Yasb.ps1` is what 710.ahk runs for the bar | `Start-Komorebi.ps1`: `tools\lib\games.ps1` (its games check), runs `tools\scrolling-rule.ps1 -AfterStart` last; `Start-Ahk.ps1`: `tools\lib\ahk-load.ps1` (it checks 710.ahk loads first); `Start-Yasb.ps1`: `tools\lib\bluetooth.ps1`; all three: `tools\lib\desktop-ready.ps1` (the desktop they wait for) |
| `scripts\Set-LockScreen.ps1` | Sets your lock-screen picture (Windows PowerShell 5.1: WinRT) | — |
| `tools\reload-stack.ps1` | SUPER+Shift+R (710.ahk's ReloadStack) and `reload bar` | — |
| `tools\apply-wallust-outputs.ps1` | The wallpaper pipeline: wallust, then every palette target | `tools\lib\lockscreen.ps1`, `tools\lib\palette.ps1` |
| `config\ahk\710.ahk` | The hotkeys, menus, and the apps it starts | its parts, `config\ahk\710\*.ahk` (see 710.ahk below), then `config\ahk\user.ahk` (last, optional) |

`tools\lib\activation.ps1` is what every install-side script loads: it loads the shared libraries
(below), `tools\lib\lockscreen.ps1`, `tools\lib\components.ps1` and the fixed steps' modules
(`tools\steps\`); it has no code of its own. Callers define `Step-Ok`, `Step-Info` and `Step-Warn`
before loading it.

## Install steps

In install's order (`710sRice install -?` lists them). Fixed steps are listed in `tools\lib\steps.ps1`
and run from `install.ps1`'s `$Steps` table; a fixed step's module, `tools\steps\<step>.ps1`, holds
its install part, the parts of uninstall that put it back, and doctor's checks for it (uninstall and
doctor keep the order: uninstall's sections, doctor's groups). Components are
`tools\components\<id>.ps1`, spliced in after their `After` step. Doctor's check Ids are what its
report lines carry; repair runs the step named on an `[XX]` line (`Step`) or the action named
(`Repair`).

| Step | Install | Uninstall puts back | Doctor (check Ids) | Repair / update |
|---|---|---|---|---|
| packages | `tools\steps\packages.ps1` (`Install-PackagesStep`); versions.md's table in `tools\lib\versions.ps1`, winget in `winget.ps1`, the probes in `probes.ps1`, the move to a pin in `topin.ps1` | `uninstall.ps1` decides what goes (versions.md's Pre-existing?, -Keep, -Force); section 5 (pins: `Remove-WingetPins`) and 6 (packages: `Uninstall-WingetPackage` -- the Nerd Font through `Invoke-MsiUninstall`, `tools\lib\msi.ps1`, after `Clear-TerminalNerdFontFaces`) in `tools\steps\packages.ps1`; 8 (PSGallery modules) in `uninstall.ps1` | `pkg:*`, `pins`, `pkg:shell-tools` (`tools\steps\packages.ps1`) | `Step=packages` |
| upgrade (named only) | `tools\steps\packages.ps1` (`Install-UpgradeStep`); `Invoke-MoveToPin` in `tools\lib\topin.ps1` | — | `pkg:*` "older than its pin" | `Step=upgrade` |
| envvars | `tools\steps\envvars.ps1` (`Install-EnvVarsStep`; first the copy of `KOMOREBI_CONFIG_HOME` / `YASB_CONFIG_HOME`, `Save-ConfigEnvVarsOriginal`; also removes the old weather variables) | same file (`Undo-ConfigEnvVars`, uninstall's section 4: the two from that copy, `DESKTOPRICE_HOME` off; it removes any old weather variables itself) | `envvars`, `weather-vars`, `weather` (same file) | `Step=envvars` |
| bluetooth | `tools\components\bluetooth.ps1` (+ `tools\lib\bluetooth.ps1`) | same file | `bluetooth` | `Step=bluetooth` |
| commands | `tools\components\commands.ps1` | same file | `commands` | `Step=commands` |
| path | `tools\steps\path.ps1` (`Install-PathStep`); PATH helpers in `tools\lib\userenv.ps1` | same file (`Undo-RiceCommandPath`, uninstall's section 4) | `path` (same file) | `Step=path` |
| wallust | `tools\steps\wallust.ps1` (`Install-WallustStep`; `Get-WallustExe`); `tools\install-wallust.ps1`, `tools\write-wallust-config.ps1` | `uninstall.ps1` sections 7 (binary), 9 (`wallust.toml`) | `wallust`, `wallust-toml` (`tools\steps\wallust.ps1`) | `Step=wallust` |
| flow | `tools\components\flow.ps1` (what the step changes: `Get-FlowSetup`); Flow's files, its own sign-in start and the snapshots in `tools\lib\flow.ps1` | same file (`Restore-FlowLauncherSettings`, `tools\lib\flow.ps1`; you keep Flow: `Restore-FlowOwnStart`, its own sign-in start back) | `flow`, `flow-startup`, `flow-prefs`, `flow-font`, `flow-fullscreen` | `Step=flow` |
| everything | `tools\components\everything.ps1` | same file | `everything`, `everything-settings` | `Step=everything` |
| sharex | `tools\components\sharex.ps1` | same file | `sharex`, `sharex-startup` | `Step=sharex` |
| theme | `tools\steps\theme.ps1` (`Install-ThemeStep`); the pipeline `tools\apply-wallust-outputs.ps1`; the wallpaper and its snapshot in `tools\lib\wallpaper.ps1` | same file, from uninstall's section 3 (`Undo-Wallpaper`, `Undo-FlowTheme`; `Restore-FlowTheme`); the Windows accent: `Undo-WindowsAccent` (`tools\lib\windows-accent.ps1`); Obsidian's vaults: `Undo-ObsidianTheme` (`tools\lib\obsidian.ps1`); section 9 (generated palette files); Terminal's colours: the terminal component | (see palette) | never run by repair |
| palette (named only) | `tools\steps\theme.ps1` (`Install-PaletteStep`: the pipeline on the current wallpaper) | — | `palette-profile`, `theme-files`, `theme-inputs`, `palette-last`, `flow-theme` (`tools\steps\theme.ps1`); `obsidian-theme` (`tools\lib\obsidian.ps1`); the terminal component's `terminal`; `lock-screen` (`tools\lib\lockscreen.ps1`) | `Step=palette` |
| monitors | `tools\steps\monitors.ps1` (`Install-MonitorsStep`); `tools\write-display-index.ps1`, `tools\lib\monitors.ps1` | `uninstall.ps1` section 9 (`display-index.local.json`) | `display-index`, `display-index-more` (`tools\steps\monitors.ps1`) | `Step=monitors`, `Repair=reload` |
| defender | `tools\components\defender.ps1` | same file | `defender` | `Step=defender` |
| profile | `tools\steps\profile.ps1` (`Install-ProfileStep`: the `$PROFILE` hook) | same file (`Remove-ShellProfile`, uninstall's section 3) | `profile` (same file) | `Step=profile` |
| terminal | `tools\components\terminal.ps1` (default shell, font; font helpers in `tools\lib\terminal.ps1`) | same file (`Restore-WindowsTerminalSettings`: default shell, font, the palette's colour scheme) | `terminal`, `terminal-default`, `terminal-font` | `Step=terminal` (`terminal`: `Step=palette`) |
| compile | `tools\steps\compile.ps1` (`Install-CompileStep`) → `tools\compile-komorebi-rules.ps1` | `uninstall.ps1` section 9 (`komorebi.json`) | `komorebi-json`, `komorebi-json-warnings`, `asc` (`tools\steps\compile.ps1`) | `Step=compile`, `Repair=reload` |
| tasks | `tools\steps\tasks.ps1` (`Install-TasksStep`: the tiling mode -- `tools\lib\tiling.ps1` --, the tasks -- `Register-Autostart` / `Register-OnDemandTasks` --, then the lock screen's part, `Install-LockScreen` in `tools\lib\lockscreen.ps1`); task plumbing in `tools\lib\tasks.ps1` | `uninstall.ps1` section 2 (`Unregister-Autostart`, `tools\steps\tasks.ps1`; `Undo-LockScreenSync`), section 9 (`tiling-mode.txt`) | `mode`, `task:*`, `task:retired` (`tools\steps\tasks.ps1`), `tiling` (`tools\lib\tiling.ps1`); `lock-screen:old` (`lockscreen.ps1`) | `Step=tasks`, `Repair=tiling:<mode>` |
| windows (-Activate) | `install.ps1` → `Install-FullTimeWindowsSettings` in `tools\lib\fulltime.ps1` | `uninstall.ps1` section 2 → `Restore-FullTimeWindowsSettings` (`fulltime.ps1`) | `windows` (`fulltime.ps1`) | `Step=windows` |

## Pieces without a step of their own

| Piece | Where |
|---|---|
| The full-time switch | `710sRice activate` / `deactivate`: `tools\lib\switch.ps1` (`Invoke-RiceSwitch`, `Invoke-Rice(De)Activate`; loaded by their rows in `710sRice.ps1`); full time's Windows settings -- saved, applied, put back (`Save-FullTimeSettings`, `Set-` / `Restore-FullTimeWindowsSettings`), install -Activate's save (`Save-FullTimeSettingsOnActivate`, before any step: no copy, no switch) and its windows step (`Install-FullTimeWindowsSettings`), doctor's `windows`: `tools\lib\fulltime.ps1`; the mode is read from the tasks (`Test-FullTimeMachine`, `tools\steps\tasks.ps1`) |
| The stack: start, stop, restart, reload | `scripts\Start-All.ps1`, `Stop-All.ps1`; `restart` / `reload` / `reload bar` in `tools\lib\stack-commands.ps1` (`Invoke-RiceRestart`, `Invoke-RiceReload`, `Invoke-RiceReloadBar`; repair runs them too); in `tools\lib\stack.ps1`: `Start-StackFromTasks`, `Stop-RunningComponents`, `Get-RunningStackNames`, `Start-AhkFromTask`, `Restart-AhkFromTask`, `Get-AhkStartedApps` / `Start-AhkStartedApps` (asks 710.ahk), the retired start tasks (`Remove-RetiredStartTasks`, `Request-RetiredAppsRestart`), doctor's `stack:*`, `stack`, `paused` (`Test-DoctorStack`, `Test-DoctorPaused`); repair's starts (`Start-RepairComponents`, `tools\lib\repair.ps1`) |
| The lock screen | `scripts\Set-LockScreen.ps1` (sets it, takes its snapshots); everything else in `tools\lib\lockscreen.ps1`: running the setter and its record (the pipeline's), install's part (`Install-LockScreen`, from the tasks step), uninstall's (`Undo-LockScreenSync` in section 2, `Undo-LockScreenPicture` in section 3), the restores (`Restore-LockScreenPolicy`, `Restore-LockScreenPicture`), `Set-LockScreenToWallpaper`, doctor's `lock-screen*` lines (`Test-DoctorLockScreen`); `deactivate` sets it again (`Set-RiceSwitchLockScreen`, `tools\lib\switch.ps1`) |
| Tiling mode (elevated komorebi) | `tools\lib\tiling.ps1`: `Get-TilingMode`, `Resolve-TilingMode`, `Get-KomorebiRunLevel`, doctor's `tiling` (`Test-DoctorTilingMode`); `710sRice tiling` (`Show-RiceTilingStatus`, `Set-RiceTilingMode`; repair's `tiling <mode>` too) |
| Palette profiles and the theme | `tools\lib\palette.ps1`, `palette-files.ps1`, `palette-expressions.ps1`, `palette-wallust.ps1`, `palette-edit.ps1`, `tools\palette-editor.ps1` / `.xaml` (its start: `tools\lib\palette-editor-start.ps1`; its roles: `tools\lib\palette-role-rows.ps1`), `tools\palette\targets\*` (one file per themed app; README there), `tools\apply-wallust-outputs.ps1`; `710sRice palette ...` in `tools\lib\palette-commands.ps1` |
| Tiling rules | `tools\compile-komorebi-rules.ps1` (`config\komorebi\base.json`, `rules.toml`, `rules.local.toml`, `games.toml`, `vendor\asc`), `tools\add-rule.ps1`, `tools\remove-rule.ps1`, `tools\update-asc.ps1`; shipped rules turned off (`[[off]]` in `rules.local.toml`): `tools\lib\rules-off.ps1` (the compiler's step, `Remove-RiceOffRules`, and what it last saw, `shipped-rules.json` in the logs folder) and `tools\rule-off.ps1` (the Turn off menu's engine: `-List`, `-Add`); the games game mode counts: `tools\lib\games.ps1` (`Get-RiceGameExes`, `scripts\Start-Komorebi.ps1`'s check; 710.ahk's `LoadGames` reads the same) |
| Screens | `tools\screens.ps1`, `tools\lib\monitors.ps1`, `tools\write-display-index.ps1` |
| Wallpaper rotation | `config\ahk\710\wallpaper-rotation.ahk` (the menu, the clock, what holds it); `tools\rotate-wallpaper.ps1` (a change: a random wallpaper from the gallery's folders, set, then `tools\apply-wallust-outputs.ps1`); in the logs folder, `wallpaper-rotation.ini` (on or off, how often, the next change) and `wallpaper-rotation.log` |
| Scrolling beside another screen | `config\ahk\710\scrolling.ahk`: SUPER+Alt+L's check (`ToggleScrolling`, `ScreenHasSideNeighbour`), and the rule's run once a display change has settled (`monitor-watcher.ahk` calls `ScrollingRuleAfterChange`) with its toast; `tools\scrolling-rule.ps1`: the rule -- when komorebi's screens changed, Scrolling beside another screen goes to Columns -- also run by `scripts\Start-Komorebi.ps1` after every komorebi start; in the logs folder, the screens it last checked (`scrolling-screens.json`) and the toast (`scrolling-rule.txt`) |
| doctor / repair / update | `tools\lib\doctor.ps1` (the groups, the checks that belong to no step, the shared helpers, the repair plan, the report; each step's checks are in its module), `tools\lib\clone.ps1` (this clone and GitHub: doctor's git calls; the version (the release tags) and which way the clone follows -- official or bleeding edge, saved in its `.git\config` --; doctor's first line, the update and local-changes lines; install's clone check; `doctor.ps1` loads it, and update uses it too), `tools\lib\repair.ps1` (the rounds, starting what's down), `tools\lib\update.ps1` (official or bleeding edge -- `-Latest` / `-Release` save the choice --: the move along the branch the clone follows, onto it when it's on the other one, then repair from the new files) |

## Shared libraries

| File | What's in it |
|---|---|
| `tools\lib\activation.ps1` | The loader: the libraries below and the fixed steps' modules (`tools\steps\`); no code of its own |
| `tools\lib\text.ps1` | Printing paths and names safely: `ConvertTo-SafePath`, `ConvertTo-SafeText` (never a user name), `Join-RiceNameList` |
| `tools\lib\snapshots.ps1` | The original-state snapshots uninstall puts back (`Save-` / `Get-` / `Remove-OriginalState`), one registry value as a snapshot (`Get-RegValueSnapshot`, `Set-RegValueFromSnapshot`), `Backup-RegistryKey` (reg.exe export to `backups\`) |
| `tools\lib\userenv.ps1` | User environment variables (`Get-` / `Set-` / `Remove-UserEnvVar`), the user PATH read and written raw (`Add-` / `Remove-UserPathEntry`, `Get-UserPathRaw`, `Test-SamePathEntry`), `Send-SettingChangeBroadcast` |
| `tools\lib\wallpaper.ps1` | `Set-DesktopWallpaper`, `Get-CurrentWallpaper`, and the wallpaper's own snapshot (`Save-` / `Restore-OriginalWallpaper`) |
| `tools\lib\apps.ps1` | Where the stack's apps are: `Get-KomorebiExe`, `Get-KomorebicExe`, `Get-YasbcExe`, `Get-AhkExe` (UI Access first), `Get-ShareXExe` |
| `tools\lib\tasks.ps1` | The task folder (`$script:TaskFolder`), `Get-TaskFullName`, `Test-Task`, `New-TaskXml`, `ConvertTo-HiddenLaunch` (run-hidden.vbs and its launch file), `Get-ComponentTaskInfo`, `Start-AsUser` |
| `tools\lib\elevation.ps1` | `Test-IsAdmin`, `Get-ProcessElevation` |
| `tools\lib\ahk.ps1` | Talking to the running 710.ahk: `Find-AhkWindow`, `Send-AhkMessage`, `Send-AhkQuit`, `Get-AhkWindowProcessId` |
| `tools\lib\ahk-load.ps1` | Will 710.ahk load? AutoHotkey's own check (`/Validate`): `Test-AhkScriptLoads`, `Format-AhkLoadError`, `Get-AhkLoadFix`; doctor's 710.ahk line when it won't load (`Get-DoctorAhkWontLoad`). Also dot-sourced by `scripts\Start-Ahk.ps1` (Windows PowerShell 5.1) |
| `tools\lib\shortcuts.ps1` | `Save-RiceShortcut`, `Read-RiceShortcut`, `Get-StartMenuProgramsDir` |
| `tools\lib\explorer.ps1` | Explorer's one restart (`Restart-Explorer`, `Wait-ExplorerRunning`, `Test-ExplorerShell`) and the tray icons kept around it (`Backup-` / `Restore-TrayIconPromotions`) |
| `tools\lib\desktop-ready.ps1` | Is the desktop up? `Test-DesktopReady`: explorer is running and its taskbar exists (the same check as `Test-ExplorerShell`). Dot-sourced by the three `scripts\Start-*.ps1` launchers (Windows PowerShell 5.1) |
| `tools\lib\fonts.ps1` | `Get-NerdFontFace`: the JetBrainsMono Nerd Font's face name, as Windows has it registered |
| `tools\lib\fulltime.ps1` | Full time's Windows settings (taskbar auto-hide, the hardening, the Startup delay): saved, applied, put back; install -Activate's save and windows step; doctor's `windows` line |
| `tools\lib\stack.ps1` | The stack's starts and stops (see Pieces) and doctor's Stack group |
| `tools\lib\tiling.ps1` | The tiling mode -- elevated komorebi or not (see Pieces) --, doctor's `tiling` line and `710sRice tiling` |
| `tools\lib\switch.ps1` | `710sRice activate` / `deactivate` (dispatcher-only: loaded by their rows) |
| `tools\lib\stack-commands.ps1` | `710sRice restart`, `reload`, `reload bar` (dispatcher-only: loaded by their rows and by `doctor -repair`'s, which runs them) |
| `tools\lib\palette-commands.ps1` | `710sRice palette`, `palette use`, `palette edit`, `palette new` (dispatcher-only: loaded by their rows) |
| `tools\lib\logs.ps1` | `710sRice logs` (dispatcher-only: loaded by its row) |
| `tools\lib\console.ps1` | 710sRice's "Press Enter to close": only in a window opened for the command alone (`Test-RiceOwnConsole`, `Wait-RiceClose`; dispatcher-only) |
| `tools\lib\flow.ps1` | Flow Launcher's files (`Get-FlowPaths`, `Read-FlowJson`, `Get-FlowField`), its own sign-in start (`Test-FlowOwnTask`, `Test-FlowRunValue`), `Stop-FlowLauncher`, the flow component's snapshots (`Save-FlowSnapshots`, `Restore-FlowLauncherSettings`), `Restore-FlowOwnStart` (uninstall, when you keep Flow) |
| `tools\lib\obsidian.ps1` | Obsidian and the palette's Obsidian target: the vaults it lists (`Get-ObsidianVaults`), the snippet's text (`Get-ObsidianSnippetText`; the accent in Obsidian's own numbers, `ConvertTo-ObsidianHsl`), a vault's snippet and appearance settings (`Set-ObsidianVaultTheme`: the snapshot, the snippet, the switch-on), uninstall's put-back (`Undo-ObsidianTheme`, `Restore-ObsidianTheme`) and doctor's `obsidian-theme` (`Test-DoctorObsidianTheme`); the target dot-sources it, `activation.ps1` loads it |
| `tools\lib\windows-accent.ps1` | Windows' accent and the palette's Windows accent target: the palette's accent everywhere Windows keeps one, Accent color on Manual (`Set-WindowsAccent`; the shades, `Get-WindowsAccentShades`; the shell's nudge, `Update-WindowsShellAccent`; DWM's colour and its news to every window, `Update-WindowsDwmColorization`), the values it snapshots (`Get-WindowsAccentSystemValues`), uninstall's put-back (`Undo-WindowsAccent`, `Restore-WindowsAccent`); the target dot-sources it, `activation.ps1` loads it |
| `tools\lib\terminal.ps1` | Windows Terminal's font faces (`Get-TerminalFontFaces`, `Set-TerminalFontFace`) and `Clear-TerminalNerdFontFaces` (uninstall, before the Nerd Font goes) |
| `tools\lib\versions.ps1` | `versions.md`'s table (`Get-VersionsTable`), `Test-WingetRow`, `Test-PinnedRow` |
| `tools\lib\winget.ps1` | winget's sources (`Get-WingetSourceArgs`) and exit codes (`Get-WingetOutcome`, `Format-WingetCode`), the version `winget list` shows, the per-user packages, `Invoke-WingetAsUser` |
| `tools\lib\msi.ps1` | Removing an MSI package without closing anything (`Get-MsiProductCode`, `Invoke-MsiUninstall`: the Nerd Font) |
| `tools\lib\probes.ps1` | What's installed, read locally (`Get-PackageVersion` and its probes), `Compare-PinVersion` |
| `tools\lib\topin.ps1` | Moving a pinned package up to its pin (`Invoke-MoveToPin`: stop the app, upgrade, start it again) |
| `tools\lib\components.ps1` | The component loader and the step order (`Get-RiceComponents`, `Get-RiceStepOrder`, `Invoke-RiceComponentPart`, `New-RiceComponentContext`) |
| `tools\lib\steps.ps1` | install's fixed steps and the named-only ones |
| `tools\lib\lockscreen.ps1` | The lock screen, but for its setter script (see Pieces): `Invoke-LockScreenSetter` and its record (the pipeline's, no dependencies), install's and uninstall's parts, the restores, doctor's check |
| `tools\lib\monitors.ps1` | The screen-number map (`display-index.local.json`) |
| `tools\lib\bluetooth.ps1` | Does this machine have a Bluetooth adapter |
| `tools\lib\palette.ps1`, `palette-edit.ps1` | Palette profiles, targets, the theme stamp |
| `tools\lib\palette-files.ps1` | Rendering a target's template and writing the palette's files (`Write-PaletteFile`); `palette.ps1` loads it, and the theme stamp covers it |
| `tools\lib\palette-expressions.ps1` | Colour expressions: reading one into a tree (`ConvertFrom-PaletteExpression`) and resolving it to a colour (`Resolve-PaletteExpression`, `Resolve-PaletteTree`); `palette.ps1` loads it, and the theme stamp covers it |
| `tools\lib\palette-wallust.ps1` | Running wallust: its arguments for a profile's source (`Get-PaletteWallustArgs`), the run (`Invoke-PaletteWallust`), reading the palette it dumps (`Read-PaletteDump`) and the palette from a source (`Get-PaletteFromSource`); `palette.ps1` loads it, and the theme stamp covers it |
| `tools\lib\palette-editor-start.ps1` | The palette editor's start, window first: the window sized and shown with its content collapsed (`Initialize-EditorWindow`), then filled and shown at once just after the first render (`Start-EditorFill`); the editor loads it |
| `tools\lib\palette-role-rows.ps1` | The palette editor's roles: a row per role (`Build-RoleRows`) and, under each, the app colors that follow it, built the first time the role is opened (`Switch-RoleOpen`, `Build-RoleAppRows`); painting them (`Update-RoleRows`, `Update-AppRows`); the editor loads it |
| `tools\lib\run-hidden.vbs` | Starts a task's program with no console window |

## Doctor's report

Groups in report order, each check's function in `tools\lib\doctor.ps1` unless named otherwise.
Component checks come at the end of their group, in install's order.

| Group | Checks |
|---|---|
| (header) | the first line: the version and which way the clone follows (`Get-DoctorHeader`, finished by the update check); `update` (`Get-DoctorUpdateResult`: against the branch the clone follows), `local-changes` (`Get-DoctorLocalChangesResult`) -- all in `tools\lib\clone.ps1` |
| Repo and command | `path` (`tools\steps\path.ps1`), `envvars`, `weather` (`tools\steps\envvars.ps1`) |
| Packages and pins | `pkg:*` (`Test-DoctorPinnedPackages`), `pins`, other packages (`Test-DoctorOtherPackages`) -- `tools\steps\packages.ps1`; `wallust` (`tools\steps\wallust.ps1`) |
| Stack | `stack` / `stack:*` (`Test-DoctorStack`), `paused` (`Test-DoctorPaused`) -- both in `tools\lib\stack.ps1`; `stack:ahk` says when 710.ahk won't load (`tools\lib\ahk-load.ps1`) |
| Tasks and tiling mode | `mode`, `task:*`, `task:retired` (`Test-DoctorTasks`, `tools\steps\tasks.ps1`), `tiling` (`tools\lib\tiling.ps1`) |
| Generated configs | `komorebi-json`, `asc` (`tools\steps\compile.ps1`), `display-index` (`tools\steps\monitors.ps1`), `wallust-toml` (`tools\steps\wallust.ps1`), `palette-profile`, `theme-files`, `theme-inputs`, `palette-last` (`tools\steps\theme.ps1`), `lock-screen` (`Test-DoctorLockScreen`, `tools\lib\lockscreen.ps1`) |
| Integrations | `flow-theme` (`tools\steps\theme.ps1`), `obsidian-theme` (`tools\lib\obsidian.ps1`), `profile` (`tools\steps\profile.ps1`), `windows` (`Test-DoctorWindowsSettings`, `fulltime.ps1`); then bluetooth, commands, flow, everything, sharex, defender, terminal (`terminal`, `terminal-default`, `terminal-font`) (components) |
| Conflicts and leftovers | `conflicts`, `komorebi-scripts` |

## 710.ahk

`config\ahk\710.ahk` keeps the directives, the environment it cleans, the paths and state folder,
then `#Include`s its parts from `config\ahk\710\` in this order -- AutoHotkey reads them as though
they were pasted in there, global code and all, so the order matters -- and `user.ahk` last. Each
part starts with a line saying what's in it; SUPER+K lists the hotkeys under the section titles
inside them (`; ====` banners), reading the parts in place (`ReadScriptText`, `keymap.ahk`).

| Part (`config\ahk\710\`) | What's in it |
|---|---|
| `komorebi.ahk` | `Komorebic`, `QueryKomorebic`, `LaunchOnCursorMonitor`, `CloseWindow`, `RedrawApp`, `EndGpuHelpers` |
| `komorebi-keys.ahk` | The window, focus, move, stack, resize, workspace and monitor hotkeys |
| `screen-move.ahk` | A window moved to another screen (SUPER+Shift+,/., SUPER+Ctrl+,/., SUPER+Alt+Shift+,/., a SUPER+drag drop, a new window `LaunchOnCursorMonitor` places): `MoveToScreen` makes the move, and 500 ms later komorebi lays every screen out again, keeping each tile's size, so a window that landed on other scaling fits its tile (`RetileKeepSizes`; `KomorebiSend` talks to komorebi's socket) |
| `window-drag.ahk` | SUPER+left-drag moves a window (dropped on a tile, it swaps with it; on another screen, it moves there) and SUPER+right-drag resizes it, the window following the edge as you drag (a tile is komorebi's to settle on release; `DragLaidOut` reads which windows are tiles): `WindowDrag`, `DragMove`, `DragKomorebiScreenAt`, `DragResize`, `DragLaidOut` |
| `sharex.ahk` | `Sharex()` and the capture hotkeys |
| `apps.ahk` | App launchers: browser, Explorer, web apps, Obsidian, Claude |
| `palette.ahk` | `PalOpen` and the themed popup every menu uses |
| `keymap.ahk` | SUPER+K: `ReadScriptText`, `ParseKeymap` (710.ahk with its parts, and user.ahk), `ToggleKeyOverlay` |
| `system-menu.ahk` | SUPER+Esc, the power / system menu: `SysMenuItems` (built at every open, with Sleep, Hibernate and Screensaver only when this PC can: `CanSleep`, `PowerCaps`), `OpenSysMenu`, `PowerOff` (Restart and Shut down through InitiateShutdownW; `FastStartupOn`, `EnableShutdownPrivilege`) |
| `terminal.ahk` | SUPER+Return |
| `flow.ahk` | `ToggleFlow`, `ToggleFlowScoped`; SUPER+Space, SUPER+S |
| `stay-awake.ahk` | Stay awake |
| `game-mode.ahk` | `games.toml`, `GameWatch` |
| `started-apps.ahk` | The apps 710.ahk starts: `StartApps` (the bar, Flow, ShareX), `RestartRetired`, the start at load |
| `flow-focus.ahk` | Focus back after a recolor restarts Flow: `StartAppsAsked` (the `710sRice.StartApps` message; its bit 8), `FlowFocusArm`, `FlowFocusWatch` |
| `yasb-watchdog.ahk` | The bar's watchdog |
| `monitor-watcher.ahk` | komorebi's monitor watcher: display-change nudges |
| `scrolling.ahk` | Scrolling beside another screen: `ToggleScrolling` (SUPER+Alt+L) and its check, `ScreenHasSideNeighbour`; `ScrollingRuleAfterChange` (runs `tools\scrolling-rule.ps1`) and its toast |
| `screens.ahk` | The Screens menu, `RunThen` |
| `window-pick.ahk` | Picking a window with a click: `PickWindow` (Quick add rule's and Turn off a shipped rule's first step) |
| `quick-rule.ahk` | Quick add rule (`QuickAddPicked`: what to match the picked window on); Remove a rule / Edit my rules |
| `rule-off.ahk` | Turn off a shipped rule (Tiling menu): `TurnOffRuleMenu`, `RuleOffPicked`, `RuleOffNow`; `OffRuleText` (an `[[off]]` as Remove a rule shows it) |
| `menus.ahk` | The menus' items (Capture, Tiling) and their state text |
| `palette-profiles.ahk` | Choosing, creating and editing palette profiles from the menu |
| `wallpaper-rotation.ahk` | Wallpaper rotation: its menu (`OpenWallpaperRotation`: SUPER+Ctrl+Alt+W, and the bar's wallpaper button through `RiceCommands`), its clock (`WallpaperRotationTick`, once a minute) and what holds a change (`WallpaperRotationHeld`); a change runs `tools\rotate-wallpaper.ps1` |
| `main-menu.ahk` | `MainMenuItems`, `RunDoctor`, `OpenMainMenu`; the messages 710sRice posts (`OnMessage`), `RiceCommands`; the tray |
| `stack-control.ahk` | `ReloadStack` (SUPER+Shift+R), `QuitStack`, `RestartStack` (SUPER+Ctrl+R) and its toast |
| (`710.ahk`, last) | `#Include *i %A_ScriptDir%\user.ahk` -- always the last line |

Doctor's "710.ahk changed since it started" compares `710.ahk`, its parts and `user.ahk` with 710.ahk's
start time (`Get-DoctorStaleText`). When 710.ahk isn't running, or has changed since, doctor asks
AutoHotkey whether it loads (`tools\lib\ahk-load.ps1`): a key `user.ahk` defines again with `::`, or
any other mistake, is a needs-you `[XX]` naming the line -- repair leaves 710.ahk alone, and
`scripts\Start-Ahk.ps1` makes the same check before it starts it (why goes in `ahk-autostart.log`). `scripts\Start-Ahk.ps1` and every `Find-AhkWindow` find 710.ahk by
its window title (the script's full path).
