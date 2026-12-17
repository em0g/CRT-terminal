# Removes what install.ps1 installed: the Windows Terminal fragment folder of CRT-terminal and the
# font Terminess Nerd Font Mono, if it was installed for the current user from this project.
#
#   .\uninstall.ps1
$ErrorActionPreference = 'Stop'
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\CRT-terminal'
if (Test-Path $fragment) {
    Remove-Item $fragment -Recurse -Force
    "Removed $fragment"
}

$fontValue = 'Terminess Nerd Font Mono (TrueType)'
$userKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$target = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts\TerminessNerdFontMono-Regular.ttf'
$value = (Get-ItemProperty $userKey -ErrorAction SilentlyContinue).$fontValue
if ($value -and ($value -eq $target)) {
    Add-Type -Namespace CrtTerminal -Name FontsOff -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int RemoveFontResource(string file);
'@
    [void][CrtTerminal.FontsOff]::RemoveFontResource($target)
    Remove-ItemProperty $userKey -Name $fontValue
    Remove-Item $target -Force -ErrorAction SilentlyContinue
    "Removed the font Terminess Nerd Font Mono for this user."
}
"Windows Terminal drops the CRT-terminal profile the next time it starts."
