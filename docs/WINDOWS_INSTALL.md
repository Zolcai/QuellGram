# Windows Install & Launch Guide

Quiet Gram for Windows is distributed as a portable ZIP (`QuietGram-windows-x64.zip`) from the [Releases](https://github.com/Zolcai/QuiteGram/releases) page. All required Visual C++ runtime DLLs are bundled alongside `QuietGram.exe`.

## Option 1: One-Line PowerShell (Recommended)

This avoids Windows Explorer's blocked-ZIP error and launches from the right working directory automatically.

1. Download **`QuietGram-windows-x64.zip`** from the latest release.
2. Press the **Windows key**, type **PowerShell**, and press **Enter**.
3. Paste this command and press **Enter**:

```powershell
$z = Get-Item "$HOME\Downloads\QuietGram-windows-x64*.zip" | Sort-Object LastWriteTime -Descending | Select-Object -First 1; if (-not $z) { Write-Error "Download QuietGram-windows-x64.zip to Downloads first."; return }; Remove-Item "$env:LOCALAPPDATA\QuietGram" -Recurse -Force -ErrorAction SilentlyContinue; Unblock-File $z; Expand-Archive $z "$env:LOCALAPPDATA\QuietGram" -Force; $exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

### Re-open Quiet Gram Later

If it is already extracted to `%LOCALAPPDATA%\QuietGram`, run:

```powershell
$exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

Or run [`scripts/windows/Install-QuietGram.ps1`](../scripts/windows/Install-QuietGram.ps1) to also create a **Quiet Gram** shortcut on your Desktop.

## Option 2: Manual Extract (No PowerShell)

1. Close any File Explorer window that has the ZIP open.
2. Open **Downloads** from the left sidebar (not *Recent*).
3. Right-click **`QuietGram-windows-x64.zip`** -> **Properties** -> check **Unblock** (if shown) -> **Apply** -> **OK**.
4. Right-click the ZIP -> **Extract All...** -> choose `C:\QuietGram` -> **Extract**.
5. Open the extracted `QuietGram` folder and double-click **`QuietGram.exe`**.

Do not run `QuietGram.exe` straight from inside the ZIP window without extracting first.

## Troubleshooting

- **"The code execution cannot proceed because `local_auth_windows_plugin.dll` was not found"**: `QuietGram.exe` was launched from inside the ZIP preview without extracting first. Use Option 1 or Option 2 above.
- **"Access to the compressed (zipped) folder is denied"**: Close other Explorer windows viewing the ZIP, unblock it in Properties, or use Option 1 above (which calls `Unblock-File` and extracts outside OneDrive).
- **Windows SmartScreen warning**: Because builds are unsigned, click **More info** -> **Run anyway**.
