$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = $PSScriptRoot
foreach ($archive in (Get-ChildItem -LiteralPath (Join-Path $root 'game-art') -Filter '*.zip')) {
    $zip = [IO.Compression.ZipFile]::OpenRead($archive.FullName)
    try {
        foreach ($entry in $zip.Entries) {
            $target = [IO.Path]::GetFullPath((Join-Path $root $entry.FullName))
            if (-not ($target.StartsWith((Join-Path $root 'assets\'), [StringComparison]::OrdinalIgnoreCase) -or $target.StartsWith((Join-Path $root 'art_source\'), [StringComparison]::OrdinalIgnoreCase))) {
                throw "Unexpected archive path"
            }
            [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $true)
        }
    }
    finally { $zip.Dispose() }
}
Write-Host 'Ready. Open project.godot in Godot and press F5.'
