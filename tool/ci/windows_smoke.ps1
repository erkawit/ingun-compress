# Installs the app, compresses a file with real clicks, and opens the result
# the way a double click does.
$ErrorActionPreference = 'Stop'
. $PSScriptRoot\ui.ps1
New-Item -ItemType Directory -Force shots, C:\Demo | Out-Null
Start-Process dist\IngUn-Compress-Setup.exe '/VERYSILENT /SUPPRESSMSGBOXES' -Wait
$exe = "$env:LOCALAPPDATA\Programs\IngUn Compress\IngUnCompress.exe"
Set-Content 'C:\Demo\รายงาน.txt' ('สวัสดี ' * 20000) -Encoding utf8
$p = Start-Process $exe '"C:\Demo\รายงาน.txt"' -PassThru
Start-Sleep 12
if ($p.HasExited) { throw "The app closed with code $($p.ExitCode)" }
(New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null
Start-Sleep 1; Shot '1-file'
# The main button is the lowest thing in the right column; its place depends on the title bar.
foreach ($y in 555, 575, 535, 595, 515, 615) {
  [Ui]::Click(840, $y); Start-Sleep 3
  if (Test-Path 'C:\Demo\รายงาน.zip') { break }
}
Shot '2-done'
if (-not (Test-Path 'C:\Demo\รายงาน.zip')) { throw 'No archive was made' }
Expand-Archive 'C:\Demo\รายงาน.zip' C:\Unpacked
if ((Get-FileHash 'C:\Unpacked\รายงาน.txt').Hash -ne (Get-FileHash 'C:\Demo\รายงาน.txt').Hash) { throw 'The archive holds something else' }
Stop-Process $p
# A double click on a locked file must lead to this app.
Copy-Item test\data\locked.ingun C:\Demo\locked.ingun
Start-Process C:\Demo\locked.ingun; Start-Sleep 10; Shot '3-double-click'
$n = @(Get-Process IngUnCompress -ErrorAction SilentlyContinue)
if ($n.Count -ne 1) { throw 'The double click did not start the app' }
Stop-Process $n
Start-Process "$env:LOCALAPPDATA\Programs\IngUn Compress\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' -Wait; Start-Sleep 3
if (Test-Path $exe) { throw 'Uninstalling left the app' }
