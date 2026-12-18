# Removes what install.ps1 installed: the Windows Terminal fragment folder of CRT-terminal, with the
# profiles changed or made with CRT-terminal Settings, the fonts install.ps1 installed for the
# current user (those noted in installed-fonts.txt there), and CRT-terminal Settings.
#
#   .\uninstall.ps1
$ErrorActionPreference = 'Stop'
if (Get-Process -Name 'CRT-terminal-Settings' -ErrorAction SilentlyContinue) {
    throw 'CRT-terminal Settings is open: close it, and run uninstall.ps1 again.'
}
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\CRT-terminal'
$manifest = Join-Path $fragment 'installed-fonts.txt'
$ours = @(if (Test-Path $manifest) { Get-Content $manifest })

$userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$userKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$values = Get-ItemProperty $userKey -ErrorAction SilentlyContinue
foreach ($leaf in $ours) {
    $target = Join-Path $userFonts $leaf
    $names = @(if ($values) {
        $values.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' -and [string]$_.Value -eq $target } | ForEach-Object Name
    })
    if (-not $names) { continue }
    if (-not ('CrtTerminal.FontsOff' -as [type])) {
        Add-Type -Namespace CrtTerminal -Name FontsOff -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int RemoveFontResource(string file);
'@
    }
    [void][CrtTerminal.FontsOff]::RemoveFontResource($target)
    foreach ($name in $names) { Remove-ItemProperty $userKey -Name $name }
    Remove-Item $target -Force -ErrorAction SilentlyContinue
    "Removed the font $($names[0] -replace ' \((TrueType|OpenType)\)$', '') for this user."
}

if (Test-Path $fragment) {
    Remove-Item $fragment -Recurse -Force
    "Removed $fragment"
}

# CRT-terminal Settings and its Start menu shortcut
$link = Join-Path ([Environment]::GetFolderPath('Programs')) 'CRT-terminal Settings.lnk'
$programs = Join-Path $env:LOCALAPPDATA 'Programs\CRT-terminal'
foreach ($path in $link, $programs) {
    if (Test-Path $path) {
        Remove-Item $path -Recurse -Force
        "Removed $path"
    }
}
"Windows Terminal drops the CRT-terminal profiles the next time it starts."
