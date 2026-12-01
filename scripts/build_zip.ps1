# Empacota o canal Roku (.zip) com separadores POSIX (/) compativeis com Roku OS
param(
    [string]$OutputZip = ""
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$distDir = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $distDir | Out-Null

if ($OutputZip -eq "") {
    $zipPath = Join-Path $distDir "XStreamIPTV-Roku.zip"
} else {
    $zipPath = $OutputZip
}

if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    # manifest na raiz
    $manifestPath = Join-Path $root "manifest"
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $manifestPath, "manifest", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null

    # Pastas obrigatorias: source, components, images
    foreach ($folder in @("source", "components", "images")) {
        $folderPath = Join-Path $root $folder
        $files = Get-ChildItem -Path $folderPath -File -Recurse
        foreach ($f in $files) {
            $rel = $f.FullName.Substring($root.Length + 1).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
    }
} finally {
    $zip.Dispose()
}

Write-Host "Pacote Roku (POSIX /) gerado com sucesso em: $zipPath"
