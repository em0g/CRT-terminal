# Builds the release zip of CRT-terminal into dist\: CRT-terminal Settings as one exe that brings the
# .NET runtime along (so it runs without installing anything), with install.ps1, uninstall.ps1, the
# shaders, the fonts and the tools. Needs the .NET 10 SDK.
#
#   .\build.ps1                    dist\CRT-terminal.zip
#   .\build.ps1 -Version v0.3.0    dist\CRT-terminal-v0.3.0.zip
param([string]$Version)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$name = 'CRT-terminal' + $(if ($Version) { "-$Version" } else { '' })
$dist = Join-Path $PSScriptRoot 'dist'
$stage = Join-Path $dist $name
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null

# the shaders must compile, as Windows Terminal compiles them
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'tools\Test-Shader.ps1') | Where-Object { $_ -notlike 'ok *' }
if ($LASTEXITCODE) { throw 'A shader does not compile.' }

$publish = Join-Path $dist 'publish'
dotnet publish settings/CrtTerminalSettings.csproj -c Release -r win-x64 --self-contained true `
    -p:PublishSingleFile=true -p:EnableCompressionInSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
    -o $publish
if ($LASTEXITCODE) { throw 'dotnet publish failed.' }

Copy-Item (Join-Path $publish 'CRT-terminal-Settings.exe'), install.ps1, uninstall.ps1, README.md, LICENSE $stage
Copy-Item src, fonts, tools $stage -Recurse

$zip = Join-Path $dist "$name.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive (Join-Path $stage '*') $zip
"Built $zip ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB)"
