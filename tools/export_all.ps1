$ErrorActionPreference = "Stop"

$ProjectDir = Resolve-Path (Join-Path $PSScriptRoot "..")
$Godot = Resolve-Path (Join-Path $ProjectDir "..\..\Godot_v4.7.1-stable_win64_console.exe")
$LogDir = Join-Path $ProjectDir "_godot_user"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$Targets = @(
    @{ Preset = "Windows Desktop"; Output = "..\PAQUET GITHUB PER DISTRIBUIR AQUI\builds\windows\Mimotchi.exe"; Log = "export-windows.log" },
    @{ Preset = "Web"; Output = "..\PAQUET GITHUB PER DISTRIBUIR AQUI\builds\web\index.html"; Log = "export-web.log" },
    @{ Preset = "macOS"; Output = "..\PAQUET GITHUB PER DISTRIBUIR AQUI\builds\macos\Mimotchi-macOS.zip"; Log = "export-macos.log" },
    @{ Preset = "Linux"; Output = "..\PAQUET GITHUB PER DISTRIBUIR AQUI\builds\linux\mimotchi-linux.x86_64"; Log = "export-linux.log" }
)

foreach ($target in $Targets) {
    $outputPath = Join-Path $ProjectDir $target.Output
    New-Item -ItemType Directory -Force -Path (Split-Path $outputPath -Parent) | Out-Null
}

foreach ($target in $Targets) {
    $preset = $target.Preset
    $outputPath = Join-Path $ProjectDir $target.Output
    $logPath = Join-Path $LogDir $target.Log
    Write-Host "Exporting $preset..."
    & $Godot --headless --log-file $logPath --path $ProjectDir --export-release $preset $outputPath
    if ($LASTEXITCODE -ne 0) {
        throw "Godot export failed for preset: $preset"
    }
}

Write-Host "All exports completed."
