# Runs adl in the interactive session (an AIR window cannot open from the ssh session), waits for it
# to exit, and prints what it wrote. Usage: run-adl.ps1 <folder> <descriptor> <timeout seconds>
param([string]$Folder, [string]$Descriptor, [int]$Timeout = 300)
$adl = "C:\Users\Tutez\Documents\AIRSDK_51.4.1\bin\adl.exe"
$out = Join-Path $Folder "adl-output.txt"
Remove-Item $out -ErrorAction SilentlyContinue
$cmd = "cmd /c cd /d `"$Folder`" && `"$adl`" $Descriptor . > `"$out`" 2>&1"
schtasks /create /tn aircompat-adl /tr $cmd /sc once /st 00:00 /it /f | Out-Null
schtasks /run /tn aircompat-adl | Out-Null
Start-Sleep -Seconds 2
$deadline = (Get-Date).AddSeconds($Timeout)
while ((Get-Process adl -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 1 }
if (Get-Process adl -ErrorAction SilentlyContinue) { Get-Process adl | Stop-Process -Force; Write-Output "TIMEOUT" }
schtasks /delete /tn aircompat-adl /f | Out-Null
if (Test-Path $out) { Get-Content $out -Encoding UTF8 }
