# Copyright (c) 2026 Médoune Mitchell Fall — MIT License
# Example test. Replace the "Build" section with the installation of your app, and $app with its process name.
param([string]$Files = "build", [string]$Out = "result")
Import-Module "$PSScriptRoot/../scripts/WindowsDesk.psm1" -Force
Start-Report $Out
$app = "sample"

Write-Section "Build"
$exe = Join-Path (Get-Location) "$app.exe"
& "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "Add-Type -Path '$PSScriptRoot\sample.cs' -OutputAssembly '$exe' -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms, System.Drawing"
Write-Check "the app is ready" (Test-Path $exe)

function Open-App([string]$From = (Get-Location)) { Start-Process $exe -WorkingDirectory $From; [bool](Find-Control $app "Save" 30) }
function Close-App { Get-Process $app -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }

Write-Section "First start"
$t = Get-Date
Write-Check "the window opens with its content" (Open-App) ("{0:0.0} s" -f ((Get-Date) - $t).TotalSeconds)
Save-Shot "first-start"
$settings = "$env:APPDATA\sample-app\settings.json"
[void](Invoke-Control $app "Name" -Mouse); Send-Text "Zoé (100 %) + 1"
Write-Check "real click on Save" (Invoke-Control $app "Save" -Mouse)
Write-Check "the app says so" (Find-Control $app "Saved")
Write-Check "the typed text is in the file" ((Get-Content -Raw $settings) -eq "Zoé (100 %) + 1") (Get-Content -Raw $settings)
Save-Shot "saved"
$width = (Get-AppWindow $app | Select-Object -First 1).Current.BoundingRectangle.Width

Write-Section "Screen at 150 %"
Close-App
$scale = Set-ScreenScale 150
Write-Check "scale applied" ($scale -eq 150) "$scale %"
[void](Open-App); $w2 = (Get-AppWindow $app | Select-Object -First 1).Current.BoundingRectangle.Width
Write-Check "the window grew with it" ($w2 / $width -gt 1.35) "$width then $w2 pixels"
Write-Check "a real click still lands on the button" ((Invoke-Control $app "Save" -Mouse) -and (Find-Control $app "Saved"))
Save-Shot "scale-150"
Write-Check "back to 100 %" ((Set-ScreenScale 100) -eq 100)
Set-AppTheme Dark; Save-Shot "dark-theme"; Set-AppTheme Light

Write-Section "Damaged settings"
Close-App
$n = Set-DamagedFile (Split-Path $settings)
Write-Check "the app still opens" (Open-App) "$n file(s) damaged"
Save-Shot "damaged-settings"

Write-Section "Fake system tools"
Close-App
$decoys = New-Decoy
[void](Open-App $decoys)   # the current folder is searched before System32
[void](Invoke-Control $app "Careful"); [void](Find-Control $app "Tool finished")
Write-Check "full path: the fake tool is not started" (-not (Get-DecoyCall $decoys))
[void](Invoke-Control $app "Careless"); Start-Sleep 2
Write-Check "bare name: the check catches it" (Get-DecoyCall $decoys) "$(Get-DecoyCall $decoys)"
Remove-Decoy $decoys

Write-Section "Health"
$cpu = Measure-Cpu $app 10
Write-Check "processor at rest under 2 %" ($cpu -lt 2) "$cpu %"
Write-Check "no port open to the network" (-not (Get-OpenPort $app))
Write-Check "no crash recorded by Windows" (-not (Get-AppCrash $app))
Close-App
exit (Complete-Report)
