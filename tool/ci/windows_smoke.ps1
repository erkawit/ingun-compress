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
# On its own the app shows folders, and colors change at once, the title bar too.
$p = Start-Process $exe -PassThru; Start-Sleep 10
(New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null; Start-Sleep 1; Shot '4-folders'
[Ui]::Click(48, 551); Start-Sleep 1; [Ui]::Click(467, 268); Start-Sleep 2; Shot '5-dark'
$saved = Get-ChildItem $env:APPDATA -Recurse -Filter ingun.json -ErrorAction SilentlyContinue | Select-Object -First 1
if ((Get-Content $saved.FullName -Raw | ConvertFrom-Json).theme -ne 'dark') { throw 'The colors did not change' }
[Ui]::Click(48, 161); Start-Sleep 2; Shot '6-dark-folders'
Stop-Process $p
# Windows can offer the app for every archive type.
$caps = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\RegisteredApplications').GetValue('IngUn Compress')
$types = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("$caps\FileAssociations")
foreach ($x in '.zip', '.7z', '.rar', '.zst') { if ($types.GetValue($x) -ne 'IngUnCompress.File') { throw "Windows is not told about $x" } }
# An update installs over the running app without questions, and opens it again.
$p = Start-Process $exe -PassThru; Start-Sleep 8
# Not -Wait: that would also wait for the app the installer opens.
$s = Start-Process dist\IngUn-Compress-Setup.exe '/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /UPDATE=1' -PassThru
if (-not $s.WaitForExit(180000)) { Shot 'error-update'; throw 'The update did not finish' }
Start-Sleep 10
$n = @(Get-Process IngUnCompress -ErrorAction SilentlyContinue)
if ($n.Count -ne 1 -or $n[0].Id -eq $p.Id) { throw 'The update did not open the app again' }
[Ui]::Click(48, 551); Start-Sleep 3; Shot '8-settings'
Stop-Process $n
# The right-click menu, run the way Explorer does.
foreach ($k in '*\shell\IngUnCompress', 'Directory\shell\IngUnCompress', 'SystemFileAssociations\.zip\shell\IngUnOpen') {
  $r = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Software\Classes\$k\command")
  if (-not $r) { throw "No menu at $k" }
  Write-Host ([Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Software\Classes\$k").GetValue('')) $r.GetValue('')
}
# Even an archive is compressed again when the menu asks for it.
$p = Start-Process $exe '--compress "C:\Demo\รายงาน.zip"' -PassThru; Start-Sleep 10; Shot '7-menu'
Stop-Process $p
Start-Process "$env:LOCALAPPDATA\Programs\IngUn Compress\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' -Wait; Start-Sleep 3
if (Test-Path $exe) { throw 'Uninstalling left the app' }
