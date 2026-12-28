# Installs version $env:FROM and presses Update in it.
$ErrorActionPreference = 'Stop'
. $PSScriptRoot\ui.ps1
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Place {
  [StructLayout(LayoutKind.Sequential)] public struct Box { public int l, t, r, b; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Box b);
}
'@
New-Item -ItemType Directory -Force shots | Out-Null
$to = (Invoke-RestMethod "$env:RELEASES/latest/download/update.json").version
if ($to -eq $env:FROM) { throw "The latest release is still $to" }
Invoke-WebRequest "$env:RELEASES/download/v$env:FROM/IngUn-Compress-Setup.exe" -OutFile old.exe
Start-Process .\old.exe '/VERYSILENT /SUPPRESSMSGBOXES' -Wait
$exe = "$env:LOCALAPPDATA\Programs\IngUn Compress\IngUnCompress.exe"
function Installed {
  (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object DisplayName -like 'IngUn Compress*').DisplayVersion
}
"Installed: $(Installed)"
if ((Installed) -ne $env:FROM) { throw 'The old version is not there' }
$p = Start-Process $exe -PassThru; Start-Sleep 20
(New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null; Start-Sleep 1; Shot '1-offer'
$p.Refresh(); $b = New-Object Place+Box
[Place]::GetWindowRect($p.MainWindowHandle, [ref]$b) | Out-Null
"Window: $($b.l) $($b.t) $($b.r) $($b.b)"
# The button is near the right end of the line at the top. Cancel takes its place, so stop once the download runs.
$work = Join-Path ([IO.Path]::GetTempPath()) 'ingun-update'
for ($y = $b.t + 44; $y -le $b.t + 110 -and -not (Test-Path $work); $y += 8) { [Ui]::Click($b.r - 84, $y); Start-Sleep 2 }
Shot '2-pressed'
if (-not (Test-Path $work)) { throw 'The update did not start' }
for ($i = 0; $i -lt 60 -and (Installed) -ne $to; $i++) { Start-Sleep 5 }
Start-Sleep 15; Shot '3-after'
"Installed: $(Installed)"
if ((Installed) -ne $to) { throw 'The new version was not installed' }
$n = @(Get-Process IngUnCompress -ErrorAction SilentlyContinue)
if ($n.Count -ne 1 -or $n[0].Id -eq $p.Id) { throw 'The new version did not open' }
"Updated from $env:FROM to $to"
