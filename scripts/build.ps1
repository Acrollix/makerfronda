$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Split-Path -Parent $PSScriptRoot)).Path
$python = Join-Path $root '.venv\Scripts\python.exe'
$name = 'FRONDA Cover Maker'
$release = Join-Path $root 'release'
$app = Join-Path $release $name
$zip = "${name}_portable.zip"
$stage = Join-Path $root ('.build-' + [guid]::NewGuid().ToString('N'))
foreach ($path in @($release, $app, "$app\Data", "$app\$name.exe", "$release\$zip")) {
    if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Unexpected link: $path"
    }
}
New-Item -ItemType Directory -Path $stage | Out-Null
$env:PYTHONPATH = "$root\src"
& $python -m PyInstaller `
  --noconfirm `
  --clean `
  --onedir `
  --contents-directory Data `
  --windowed `
  --icon "$root\resources\images\fronda.ico" `
  --manifest "$root\resources\app.manifest" `
  --name 'FRONDA Cover Maker' `
  --paths "$root\src" `
  --add-data "$root\qml;qml" `
  --add-data "$root\resources;resources" `
  --distpath "$stage" `
  --workpath "$stage\work" `
  --specpath "$stage\work" `
  "$root\src\fronda\main.py"

if ($LASTEXITCODE -ne 0) { throw "PyInstaller failed: $stage" }
foreach ($file in @("$name.exe", 'Data\python312.dll', 'Data\qml\Main.qml', 'Data\resources\templates\Prevyu.psd', 'Data\resources\fonts\BRAVORG.otf', 'Data\resources\fonts\CASCADIACODE.ttf')) {
    if (!(Test-Path -LiteralPath "$stage\$name\$file" -PathType Leaf)) { throw "Missing $file" }
}
# Qt 6.11 uses the Windows ICU API. A different ICU from PATH can be
# collected by PyInstaller and break the QtCore import before startup.
foreach ($dll in @('icuuc.dll', 'icudt78.dll')) {
    $foreign = "$stage\$name\Data\$dll"
    if (Test-Path -LiteralPath $foreign -PathType Leaf) {
        Move-Item -LiteralPath $foreign -Destination "$stage\$dll"
    }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory("$stage\$name", "$stage\$zip", [IO.Compression.CompressionLevel]::Optimal, $true)

# Replace managed files only. Preserve exports and other local files outside Data.
[IO.Directory]::CreateDirectory($app) | Out-Null
[IO.Directory]::CreateDirectory("$stage\previous\$name") | Out-Null
$installed = @()
$previous = @()
try {
    foreach ($item in @("$name\$name.exe", "$name\Data", $zip)) {
        if (Test-Path -LiteralPath "$release\$item") {
            Move-Item -LiteralPath "$release\$item" -Destination "$stage\previous\$item"
            $previous += $item
        }
        Move-Item -LiteralPath "$stage\$item" -Destination "$release\$item"
        $installed += $item
    }
} catch {
    foreach ($item in $installed) { Move-Item -LiteralPath "$release\$item" -Destination "$stage\$item" }
    foreach ($item in $previous) { Move-Item -LiteralPath "$stage\previous\$item" -Destination "$release\$item" }
    throw
}
if ((Resolve-Path -LiteralPath $stage).Path -eq $stage -and (Split-Path $stage -Parent) -eq $root -and
    !((Get-Item -LiteralPath $stage).Attributes -band [IO.FileAttributes]::ReparsePoint) -and
    !(Get-ChildItem -LiteralPath $stage -Force -Recurse -Attributes ReparsePoint)) {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
Write-Host "Portable: $app"
Write-Host "ZIP: $release\$zip"
