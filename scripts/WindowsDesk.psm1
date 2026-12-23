# Copyright (c) 2026 Médoune Mitchell Fall — MIT License
# WindowsDesk: drive, photograph and check a desktop app on a disposable Windows machine (PowerShell 7).
# Some functions change the screen, the theme and PATH: never load it on a computer that someone uses.
if (-not $env:GITHUB_ACTIONS -and $env:DESK_DISPOSABLE -ne "yes") {
  throw "This module is for a disposable machine (GitHub Actions). On a virtual machine you can throw away, set DESK_DISPOSABLE=yes."
}
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Desk {
  [StructLayout(LayoutKind.Sequential)] public struct Point { public int X, Y; }
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(Point p, uint f);
  [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int t, out uint x, out uint y);
  [DllImport("user32.dll", EntryPoint="SystemParametersInfoW")] static extern bool Parameter(uint a, int b, IntPtr c, uint d);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeoutW(IntPtr h, uint m, IntPtr w, string l, uint f, uint t, out IntPtr r);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr i);
  public static int Scale() { uint x, y; GetDpiForMonitor(MonitorFromPoint(new Point(), 1), 0, out x, out y); return (int)Math.Round(x * 100 / 96.0); }
  public static void SetScale(int steps) { Parameter(0x009F, steps, IntPtr.Zero, 1); }
  public static void ThemeChanged() { IntPtr r; SendMessageTimeoutW(new IntPtr(0xffff), 0x1A, IntPtr.Zero, "ImmersiveColorSet", 2, 2000, out r); }
  public static void Click(int x, int y, bool right) {
    SetCursorPos(x, y); System.Threading.Thread.Sleep(250);
    mouse_event(right ? 8u : 2u, 0, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(right ? 16u : 4u, 0, 0, 0, UIntPtr.Zero);
  }
}
"@
# Real pixels, whatever the screen scale.
[void][Desk]::SetThreadDpiAwarenessContext([IntPtr]::new(-4))
$UIA = [Windows.Automation.AutomationElement]
$Scope = [Windows.Automation.TreeScope]
$Any = [Windows.Automation.Condition]::TrueCondition
$Out = $null; $Passed = 0; $Failed = 0; $Shots = 0; $FirstScale = [Desk]::Scale()

# ---- Report ----
function Start-Report([string]$Folder) { $script:Out = (New-Item -ItemType Directory -Force $Folder).FullName }
function AddLine($t) { Write-Host $t; Add-Content -Encoding utf8 "$Out/report.txt" $t }
function Write-Section([string]$Title) { AddLine "`n$Title" }
function Write-Check([string]$Name, $Ok, [string]$Detail = "") {
  if ($Ok) { $script:Passed++ } else { $script:Failed++ }
  AddLine "$(if ($Ok) { '  ok    ' } else { '  FAIL  ' })$Name$(if ($Detail) { "  [$Detail]" })"
}
# Last line of a test script: exit (Complete-Report)
function Complete-Report { AddLine "`n$Passed passed, $Failed failed"; if ($Failed -or -not $Passed) { 1 } else { 0 } }
function Save-Shot([string]$Name) {
  $b = [Windows.Forms.SystemInformation]::VirtualScreen
  $i = [Drawing.Bitmap]::new($b.Width, $b.Height); $g = [Drawing.Graphics]::FromImage($i)
  try { $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $i.Size); $script:Shots++; $i.Save(("{0}/{1:00}-{2}.png" -f $Out, $Shots, $Name)) }
  catch { AddLine "  no screenshot for ${Name}: $_" } finally { $g.Dispose(); $i.Dispose() }
}

# ---- Look ----
function Wait-Until([scriptblock]$Condition, [double]$Seconds = 15) {
  $end = (Get-Date).AddSeconds($Seconds)
  do { if (& $Condition) { return $true }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end)
  return $false
}
# -App is the process name without .exe
function Get-AppWindow([Parameter(Mandatory)][string]$App) {
  $ids = @((Get-Process $App -ErrorAction SilentlyContinue).Id)
  $UIA::RootElement.FindAll($Scope::Children, $Any) | Where-Object { $_.Current.ProcessId -in $ids }
}
function Get-Control([Parameter(Mandatory)][string]$App) {
  foreach ($w in Get-AppWindow $App) { foreach ($e in $w.FindAll($Scope::Descendants, $Any)) {
    try { [pscustomobject]@{ Role = $e.Current.ControlType.ProgrammaticName -replace "ControlType\."; Name = $e.Current.Name; Box = $e.Current.BoundingRectangle; Hidden = $e.Current.IsOffscreen; Element = $e } } catch {}
  } }
}
# Name accepts wildcards: "Save*"
function Find-Control([Parameter(Mandatory)][string]$App, [Parameter(Mandatory)][string]$Name, [double]$Seconds = 8, [string]$Role = "*") {
  $end = (Get-Date).AddSeconds($Seconds)
  do {
    $c = Get-Control $App | Where-Object { $_.Name -like $Name -and $_.Role -like $Role -and -not $_.Hidden } | Select-Object -First 1
    if ($c) { return $c }
    Start-Sleep -Milliseconds 400
  } while ((Get-Date) -lt $end)
}

# ---- Act ----
function Send-Click([double]$X, [double]$Y, [switch]$Right, [int]$Count = 1) { for ($k = 0; $k -lt $Count; $k++) { [Desk]::Click($X, $Y, $Right) } }
# Runs the control's action without the pointer. -Mouse: a real click in its centre.
function Invoke-Control([Parameter(Mandatory)][string]$App, [Parameter(Mandatory)][string]$Name, [switch]$Mouse, [double]$Seconds = 8) {
  $c = Find-Control $App $Name $Seconds
  if (-not $c) { return $false }
  $p = $null
  if (-not $Mouse -and $c.Element.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern, [ref]$p)) { $p.Invoke(); return $true }
  Send-Click ($c.Box.X + $c.Box.Width / 2) ($c.Box.Y + $c.Box.Height / 2)
  return $true
}
# Shortcuts, SendKeys syntax: "^s" is Ctrl+S, "{ENTER}", "%{F4}"
function Send-Keys([string]$Keys) { [Windows.Forms.SendKeys]::SendWait($Keys); Start-Sleep -Milliseconds 200 }
function Send-Text([string]$Text) { Send-Keys ($Text -replace '[+^%~(){}\[\]]', '{$0}') }

# ---- Screen ----
# Scale in percent, without signing out. Returns the scale really applied.
function Set-ScreenScale([int]$Percent, [int]$Width = 1920, [int]$Height = 1080) {
  if (Get-Command Set-DisplayResolution -ErrorAction SilentlyContinue) { Set-DisplayResolution -Width $Width -Height $Height -Force | Out-Null; Start-Sleep 3 }
  $all = 100, 125, 150, 175, 200, 225, 250, 300, 350
  [Desk]::SetScale($all.IndexOf($Percent) - $all.IndexOf($FirstScale)); Start-Sleep 4
  [Desk]::Scale()
}
function Set-AppTheme([ValidateSet("Light", "Dark")][string]$Theme) {
  Set-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize AppsUseLightTheme ([int]($Theme -eq "Light"))
  [Desk]::ThemeChanged(); Start-Sleep 2
}

# ---- Health ----
# Percent of one core. For a WebView2 app, add msedgewebview2 to -App.
function Measure-Cpu([Parameter(Mandatory)][string[]]$App, [int]$Seconds = 15) {
  $sum = { (Get-Process $App -ErrorAction SilentlyContinue | Measure-Object CPU -Sum).Sum }
  $before = & $sum; Start-Sleep $Seconds; [Math]::Round(100 * ((& $sum) - $before) / $Seconds, 1)
}
# Ports reachable from the network (not only from the machine itself)
function Get-OpenPort([Parameter(Mandatory)][string]$App) {
  $ids = @((Get-Process $App -ErrorAction SilentlyContinue).Id)
  Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.OwningProcess -in $ids -and $_.LocalAddress -notin "127.0.0.1", "::1" }
}
function Get-AppCrash([Parameter(Mandatory)][string]$App) {
  Get-WinEvent -FilterHashtable @{ LogName = "Application"; ProviderName = "Application Error", ".NET Runtime" } -ErrorAction SilentlyContinue | Where-Object Message -match ([regex]::Escape("$App.exe"))
}
# Replaces each settings file with a different kind of garbage. Returns the number of files.
function Set-DamagedFile([Parameter(Mandatory)][string]$Folder, [string]$Filter = "*.json") {
  $junk = '{"a":', "`0`0`0", "[[[[", '{"port":"-1","theme":{"x":[1]}}', ""; $k = 0
  Get-ChildItem $Folder -File -Filter $Filter | ForEach-Object { [IO.File]::WriteAllText($_.FullName, $junk[$k++ % $junk.Count]) }
  $k
}

# ---- Decoys: harmless programs named like system tools. They only write down that they were started. ----
function New-Decoy([string[]]$Name = @("powershell", "cmd", "reg", "tar")) {
  $d = (New-Item -ItemType Directory -Force (Join-Path ([IO.Path]::GetTempPath()) "decoys-$([guid]::NewGuid().ToString('N'))")).FullName
  Set-Content "$d\decoy.cs" 'public class Decoy { public static void Main() { System.IO.File.AppendAllText(System.AppDomain.CurrentDomain.BaseDirectory + "calls.txt", System.Environment.CommandLine + "\n"); } }'
  & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "Add-Type -Path '$d\decoy.cs' -OutputAssembly '$d\decoy.exe' -OutputType ConsoleApplication"
  foreach ($n in $Name) { Copy-Item "$d\decoy.exe" "$d\$n.exe" }
  & "$d\$($Name[0]).exe"
  if (-not (Test-Path "$d\calls.txt")) { throw "The decoys do not work, so the check would prove nothing." }
  Remove-Item "$d\calls.txt"
  $env:PATH = "$d;$env:PATH"
  $d
}
function Get-DecoyCall([Parameter(Mandatory)][string]$Folder) { if (Test-Path "$Folder\calls.txt") { Get-Content "$Folder\calls.txt" } }
function Remove-Decoy([Parameter(Mandatory)][string]$Folder) { $env:PATH = $env:PATH.Replace("$Folder;", "") }

Export-ModuleMember -Function *-*
