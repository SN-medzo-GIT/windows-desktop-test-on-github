---
name: windows-desktop-test-on-github
description: Tests a Windows desktop app (Tauri, Electron, WebView2, .NET, Qt, any .exe or .msi) on a real, disposable Windows machine lent by GitHub Actions, from Linux, macOS or Windows, with real clicks, real typing, screenshots, enlarged screens (125 to 200 %), damaged settings and fake system tools. Use when someone has no Windows computer but ships a Windows version, asks "does it work on Windows?", wants an installer or its removal checked, sees a bug only on Windows or only on an enlarged screen, or wants to know whether the Windows app calls system tools unsafely. Not for a web page or for code that unit tests on Windows already cover.
license: MIT
compatibility: A GitHub repository with Actions enabled, git, bash and the GitHub CLI (gh) signed in with the workflow scope. The test itself runs on GitHub's windows-2025 machine with PowerShell 7.
metadata:
  author: Médoune Mitchell Fall
---

# Windows desktop test on GitHub

GitHub's Windows machines have a real desktop session. A script can install the app there, click in it, photograph the screen and send everything back. The machine is thrown away afterwards, so you can also break things on it.

## 1. Put the files in the app's repository

| File | Role |
| --- | --- |
| `.github/workflows/windows-desk.yml` | gets a machine, runs the test, keeps the result 7 days |
| `scripts/WindowsDesk.psm1` | the functions: look, click, type, photograph, measure |
| `scripts/run.sh` | starts it from your computer and brings the result back |
| `example/test.ps1` | the model to copy for your own test (`example/sample.cs` is its small app) |

GitHub only offers a manual start for a workflow that exists on the **default branch**. Pushing it is a change to the person's repository: do it only if they agree.

**Look at who can see the repository first.** In a public repository, the logs, screenshots and report can be opened by anyone. Never show a real account, a key or an unreleased product there.

## 2. Write the test

```powershell
param([string]$Files, [string]$Out)
Import-Module "$PSScriptRoot/../scripts/WindowsDesk.psm1" -Force
Start-Report $Out

Write-Section "Installation"
$setup = Get-ChildItem -Recurse $Files -Filter *-setup.exe | Select-Object -First 1
$p = Start-Process $setup.FullName "/S" -PassThru -Wait          # NSIS; for an .msi: msiexec /i "file" /qn
Write-Check "silent installation" ($p.ExitCode -eq 0) "code $($p.ExitCode)"

Write-Section "First start"
Start-Process "$env:LOCALAPPDATA\MyApp\myapp.exe"
Write-Check "the content is shown" (Find-Control myapp "Settings" 40)
Save-Shot "first-start"
Write-Check "settings page" (Invoke-Control myapp "Settings" -Mouse)
exit (Complete-Report)
```

| Function | Use |
| --- | --- |
| `Get-Control app` | every control: role, name, place. Print it first to learn the names. |
| `Find-Control app "Save*" 8` | waits up to 8 seconds, returns the control or nothing |
| `Invoke-Control app "Save"` | runs the button's action; `-Mouse` makes a real click |
| `Send-Click x y`, `Send-Text`, `Send-Keys "^s"` | real pointer and keyboard |
| `Save-Shot name` | the whole screen |
| `Set-ScreenScale 150` | changes the scale without signing out, returns the one really applied |
| `Set-AppTheme Dark` | dark or light |
| `Set-DamagedFile folder` | replaces the settings files with garbage: the app must still open |
| `New-Decoy`, `Get-DecoyCall`, `Remove-Decoy` | fake `powershell`, `cmd`, `reg`, `tar` that write down who starts them |
| `Measure-Cpu`, `Get-OpenPort`, `Get-AppCrash` | load at rest, ports open to the network, crashes recorded by Windows |

`app` is the process name without `.exe`.

## 3. Run it

Commit, push, then:

```bash
scripts/run.sh result1 script=tests/windows.ps1 build_run=123456789 artifact=windows
```

- `build_run` is the number of the run that built the app, `artifact` the name of what it kept. Leave both out when the script gets the app itself.
- The exit code is 0 only when every check passed. A new start on the same branch cancels the one in progress.
- **Open the screenshots.** A green check does not tell you that a page is readable, or that it is not blank.

## 4. What is worth checking

1. Installation, first start, every page, second start, removal (files, menu shortcut, `Run` key, "Installed apps" entry).
2. Everything again at 150 %: most laptops are at 125 or 150 %. Menus, popups and anything placed by pixel coordinates often break there.
3. An update installed while the app is open: the person's data must stay.
4. Damaged settings, and the app started twice.
5. Fake system tools. Start the app **from the decoy folder** (`-WorkingDirectory`): for a bare name, Windows looks in the current folder before `System32`, and in `PATH` last. An app that starts tools by their full path never touches the decoys.
6. The defect put back on purpose, at least once, to see the check fail. A check that cannot fail proves nothing.

## Known traps

| Symptom | Cause and fix |
| --- | --- |
| The first start takes 10 seconds, then the checks fail | New machine, cold disk. Wait for the content (`Find-Control … 40`), not for the window or a fixed time. |
| Clicks land beside the button at 150 % | Coordinates mixed with a program that does not know the scale. The module works in real pixels: take the places from `Find-Control`. |
| The app stays small after `Set-ScreenScale` | Many apps read the scale when they start. Close and reopen the app. |
| `Set-ScreenScale` returns another value | The screen is too small for that scale. Keep 1920 x 1080 or more. |
| A name is not found | The machine is in English: the app may show its English texts. Print `Get-Control`. |
| Processor always at 0 for a WebView2 app | The work is done in another process: `Measure-Cpu myapp, msedgewebview2`. |
| A notification does not appear | Windows Server may keep it silent. Open the centre with Win+N, or check what the app recorded. |
| `git push` refuses the workflow file | The sign-in lacks the scope: the person runs `gh auth refresh -s workflow`. |

## Limits

It is Windows Server, in English, on a virtual machine: no sound, no microphone, no graphics card, no SmartScreen warning as a real person would see it, no ARM. Say so in your report instead of letting people believe it was tested.

`Set-ScreenScale` relies on a Windows setting that Microsoft does not document: always check the value it returns.

The module refuses to load outside GitHub Actions, because it changes the screen, the theme and `PATH`. On a virtual machine you can throw away, set `DESK_DISPOSABLE=yes`. Test only apps you have the right to test.

---
© 2026 Médoune Mitchell Fall — MIT License. Keep this notice when you copy or adapt this skill. Source: https://github.com/SN-medzo-GIT/windows-desktop-test-on-github
