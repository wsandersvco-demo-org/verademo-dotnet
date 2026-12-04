<#
.SYNOPSIS
Packages a C# project's source into a single ZIP for Veracode static analysis.

.DESCRIPTION
Recursively zips .cs, .cshtml, .razor, .csproj, .sln, .slnx, .props, .targets, .json, .config
and .resx files from ProjectRoot. From any obj/ directory only project.assets.json is kept
(run `dotnet restore` first so it exists). bin/, .git/, node_modules/ and similar are skipped.
Entry names are relative to ProjectRoot and use forward slashes.

.PARAMETER ProjectRoot
Root of the project to package. Defaults to the current directory.

.PARAMETER OutputZip
Path of the ZIP to create. Defaults to veracode-src.zip in the parent of ProjectRoot, so the
archive can never include itself. An existing file is overwritten.

.EXAMPLE
./New-VeracodeSourcePackage.ps1 -ProjectRoot ./app -OutputZip ./veracode-src.zip
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = '.',
    [string]$OutputZip
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = '.'
$OutputZip = 'dotnet-source.zip'

$includedExtensions = '.cs', '.cshtml', '.razor', '.csproj', '.sln', '.slnx',
                      '.props', '.targets', '.json', '.config', '.resx'

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    Write-Error "ProjectRoot '$ProjectRoot' does not exist or is not a directory."
    exit 1
}
$root = (Resolve-Path -LiteralPath $ProjectRoot).ProviderPath.TrimEnd('/', '\')

if (-not $OutputZip) {
    $parent = Split-Path -Path $root -Parent
    $OutputZip = Join-Path $(if ($parent) { $parent } else { $root }) 'veracode-src.zip'
}
if (-not [System.IO.Path]::IsPathRooted($OutputZip)) {
    $OutputZip = Join-Path (Get-Location).ProviderPath $OutputZip
}
$zipPath = [System.IO.Path]::GetFullPath($OutputZip)

# Yields the files to package under $Dir, pruning excluded directories as it goes.
function Get-PackageFile([string]$Dir) {
    foreach ($item in Get-ChildItem -LiteralPath $Dir -Force) {
        if ($item.PSIsContainer) {
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
            if ($item.Name -in $excludedDirs) { continue }
            if ($item.Name -eq 'obj') {
                $assets = Join-Path $item.FullName 'project.assets.json'
                if (Test-Path -LiteralPath $assets -PathType Leaf) { Get-Item -LiteralPath $assets }
                continue
            }
            Get-PackageFile $item.FullName
        }
        elseif ($item.Extension -in $includedExtensions -and $item.FullName -ne $zipPath) {
            $item
        }
    }
}

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

$count = 0
$sawAssets = $false
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in Get-PackageFile $root) {
        $entryName = $file.FullName.Substring($root.Length).TrimStart('/', '\') -replace '\\', '/'
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $file.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal)
        if ($file.Name -eq 'project.assets.json') { $sawAssets = $true }
        $count++
    }
}
finally {
    $zip.Dispose()
}

if ($count -eq 0) {
    Remove-Item -LiteralPath $zipPath -Force
    Write-Error "No matching files found under '$root'."
    exit 1
}
if (-not $sawAssets) {
    Write-Warning 'No project.assets.json found; run `dotnet restore` first so Veracode can resolve dependencies.'
}

$sizeMb = [math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 2)
Write-Host "Packaged $count files into $zipPath ($sizeMb MB)"
