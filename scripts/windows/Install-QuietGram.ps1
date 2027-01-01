$ErrorActionPreference = 'Stop'

$zip = Get-Item "$HOME\Downloads\QuietGram-windows-x64*.zip" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $zip) {
    throw "Could not find QuietGram-windows-x64.zip in $HOME\Downloads. Download it from GitHub Releases first."
}

$installDir = "$env:LOCALAPPDATA\QuietGram"
Write-Host "Installing from: $($zip.Name)"
Unblock-File -Path $zip.FullName

if (Test-Path $installDir) {
    Remove-Item -Path $installDir -Recurse -Force
}

Expand-Archive -Path $zip.FullName -DestinationPath $installDir -Force

$exe = Get-ChildItem -Path $installDir -Filter "QuietGram.exe" -Recurse | Select-Object -First 1
if (-not $exe) {
    throw "QuietGram.exe was not found inside $installDir."
}

# Create a Desktop shortcut with the proper working directory so all DLLs load.
$desktop = [Environment]::GetFolderPath('Desktop')
$shortcutPath = Join-Path $desktop "Quiet Gram.lnk"
$wsh = New-Object -ComObject WScript.Shell
$shortcut = $wsh.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $exe.FullName
$shortcut.WorkingDirectory = $exe.DirectoryName
$shortcut.IconLocation = "$($exe.FullName),0"
$shortcut.Description = "Quiet Gram"
$shortcut.Save()

Write-Host "Installed to: $($exe.DirectoryName)"
Write-Host "Desktop shortcut created: $shortcutPath"
Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName
