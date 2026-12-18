# Installs CRT-terminal for the current user: Windows Terminal profiles with the look of
# cool-retro-term's profiles, their color scheme, their fonts, and CRT-terminal Settings when it is
# there. Nothing needs administrator rights.
#
#   .\install.ps1           the profiles as in cool-retro-term, with noise, flickering and the rest
#   .\install.ps1 -Still    the same profiles standing still: Windows Terminal then draws only when
#                           the text changes, which saves the graphics card (run it again without
#                           -Still to go back)
#
# What it does:
#  - copies the shaders and the icon into Windows Terminal's fragment folder,
#      %LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\CRT-terminal
#    A profile changed with CRT-terminal Settings keeps its values, and the profiles made with it
#    stay.
#  - writes crt-terminal.json there: the profiles, named "CRT-terminal (<profile>)", and the color
#    scheme "CRT-terminal" (Windows Terminal reads fragments by itself; settings.json is not touched)
#  - installs the fonts the profiles use for the current user, those that are not installed, and
#    notes them in installed-fonts.txt there, for uninstall.ps1
#  - copies CRT-terminal Settings (CRT-terminal-Settings.exe, in the release zip) to
#    %LOCALAPPDATA%\Programs\CRT-terminal and adds it to the Start menu
#
# Windows Terminal shows the profiles in its dropdown the next time it starts.
# .\uninstall.ps1 takes it all away again.
param([switch]$Still)
$ErrorActionPreference = 'Stop'
if (Get-Process -Name 'CRT-terminal-Settings' -ErrorAction SilentlyContinue) {
    throw 'CRT-terminal Settings is open: close it, and run install.ps1 again.'
}
$src = Join-Path $PSScriptRoot 'src'
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\CRT-terminal'
# the first line of a profile's file that CRT-terminal Settings wrote
$editedMark = '// Edited with CRT-terminal Settings.'

function Test-Edited([string]$file) {
    (Test-Path $file) -and (Get-Content $file -TotalCount 1) -eq $editedMark
}

# The "settings" line of a profile's file. In a file CRT-terminal Settings wrote, it has the
# profile's name, font, size and command line.
function Read-ProfileSettings([string]$file) {
    foreach ($line in Get-Content $file -TotalCount 12) {
        if ($line -match '^// settings: (\{.*\})\s*$') { return $Matches[1] | ConvertFrom-Json }
    }
}

# cool-retro-term's window opacity (CRT_WINDOW_OPACITY) in a profile's file
function Get-WindowOpacity([string]$file) {
    if ((Get-Content $file -Raw) -match '(?m)^#define CRT_WINDOW_OPACITY\s+([0-9.]+)') { [double]$Matches[1] } else { 1.0 }
}

# cool-retro-term's profiles (src\profiles.csv): the shader with the profile's values (in src),
# the font, its file (in fonts) and its size in points
$profiles = @(Import-Csv (Join-Path $src 'profiles.csv') | ForEach-Object {
    @{ Name = $_.Name; Shader = $_.Shader; Face = $_.Face; Font = $_.Font; Size = [double]$_.Size }
})

# --- the shaders and the icon ---
New-Item -ItemType Directory -Force $fragment | Out-Null
Get-ChildItem $fragment -Filter '*-still.hlsl' | Remove-Item -Force
Copy-Item (Join-Path $src '*.hlsli'), (Join-Path $src 'crt-terminal.png') $fragment -Force
foreach ($p in $profiles) {
    $file = Join-Path $fragment $p.Shader
    if (Test-Edited $file) {
        # changed with CRT-terminal Settings: its values stay, and so do its font and command line
        $s = Read-ProfileSettings $file
        if ($s.face) { $p.Face = $s.face }
        if ($s.size) { $p.Size = [double]$s.size }
        if ($s.commandline) { $p.Command = $s.commandline }
    }
    else {
        Copy-Item (Join-Path $src $p.Shader) $file -Force
    }
}
# the profiles made with CRT-terminal Settings
foreach ($f in Get-ChildItem $fragment -Filter 'crt-custom-*.hlsl' | Sort-Object Name) {
    if (-not (Test-Edited $f.FullName)) { continue }
    $s = Read-ProfileSettings $f.FullName
    if (-not $s.name -or -not $s.face -or -not $s.size) { continue }
    $p = @{ Name = $s.name; Shader = $f.Name; Face = $s.face; Size = [double]$s.size }
    if ($s.commandline) { $p.Command = $s.commandline }
    $profiles += $p
}
foreach ($p in $profiles) {
    # cool-retro-term's window opacity needs the profile's opacity at 0 (see below)
    $p.SeeThrough = (Get-WindowOpacity (Join-Path $fragment $p.Shader)) -lt 1
}
if ($Still) {
    # a still variant of each profile: the same values, with nothing that moves
    foreach ($p in $profiles) {
        $stillShader = $p.Shader -replace '\.hlsl$', '-still.hlsl'
        "// Made by install.ps1 -Still: $($p.Name), standing still.`n#define CRT_ANIMATE 0`n#include `"$($p.Shader)`"`n" |
            Set-Content (Join-Path $fragment $stillShader) -Encoding utf8 -NoNewline
        $p.Shader = $stillShader
    }
}

# --- the fonts, for this user ---
$userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$userKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$fontKeys = $userKey, 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
$manifest = Join-Path $fragment 'installed-fonts.txt'
$ours = @(if (Test-Path $manifest) { Get-Content $manifest })
# a font counts as installed when a font file of the same name is registered, for this user or all
$registered = foreach ($key in $fontKeys) {
    $values = Get-ItemProperty $key -ErrorAction SilentlyContinue
    if ($values) {
        $values.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { Split-Path ([string]$_.Value) -Leaf }
    }
}
$added = 0
# the fonts of cool-retro-term's profiles, also when a profile now uses another font
foreach ($row in Import-Csv (Join-Path $src 'profiles.csv')) {
    $file = Join-Path $PSScriptRoot "fonts\$($row.Font)"
    $leaf = Split-Path $file -Leaf
    if ($registered -contains $leaf) { continue }
    if ($added -eq 0) {
        New-Item -ItemType Directory -Force $userFonts | Out-Null
        if (-not (Test-Path $userKey)) { New-Item $userKey -Force | Out-Null }
        Add-Type -Namespace CrtTerminal -Name Fonts -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string file);
[DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint msg, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);
'@
    }
    $target = Join-Path $userFonts $leaf
    Copy-Item $file $target -Force
    $kind = if ($leaf -like '*.otf') { 'OpenType' } else { 'TrueType' }
    New-ItemProperty $userKey -Name "$($row.Face) ($kind)" -Value $target -PropertyType String -Force | Out-Null
    [void][CrtTerminal.Fonts]::AddFontResource($target)
    $ours += $leaf
    $registered += $leaf
    $added++
    "Installed the font $($row.Face) for this user."
}
if ($added) {
    $r = [IntPtr]::Zero
    [void][CrtTerminal.Fonts]::SendMessageTimeout([IntPtr]0xffff, 0x001D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)   # WM_FONTCHANGE
}
if ($ours) { $ours | Sort-Object -Unique | Set-Content $manifest -Encoding utf8 }

# --- the profiles and the color scheme ---
$shell = if (Get-Command pwsh.exe -ErrorAction SilentlyContinue) { 'pwsh.exe -NoLogo' } else { 'powershell.exe -NoLogo' }

# The colors cool-retro-term's terminal draws with: the shader turns them into the phosphor's color.
$scheme = [ordered]@{
    name = 'CRT-terminal'
    background = '#000000'; foreground = '#FFFFFF'
    cursorColor = '#FFFFFF'; selectionBackground = '#FFFFFF'
    black = '#000000'; red = '#FF2B2B'; green = '#1CAC78'; yellow = '#F8D568'
    blue = '#2B6CC4'; purple = '#FF1DCE'; cyan = '#18A7B5'; white = '#B3B3B3'
    brightBlack = '#6A6A6A'; brightRed = '#FD5E53'; brightGreen = '#A8E4A0'; brightYellow = '#FEFE22'
    brightBlue = '#9ACEEB'; brightPurple = '#FC74FD'; brightCyan = '#ECEABE'; brightWhite = '#FFFFFF'
}

$json = [ordered]@{
    '$help' = 'Made by CRT-terminal''s install.ps1 and CRT-terminal Settings; uninstall.ps1 removes it.'
    profiles = @(foreach ($p in $profiles) {
        [ordered]@{
            name = "CRT-terminal ($($p.Name))"
            commandline = if ($p.Command) { $p.Command } else { $shell }
            startingDirectory = '%USERPROFILE%'
            icon = 'crt-terminal.png'
            colorScheme = 'CRT-terminal'
            font = [ordered]@{ face = $p.Face; size = $p.Size }
            padding = '0'
            cursorShape = 'filledBox'
            scrollbarState = 'hidden'
            # Windows Terminal paints its own background layer at the profile's opacity under the
            # shader's picture, and only what both let through shows. At 0 that layer is clear and the
            # window stays transparent, so the shader's alpha alone decides how much shows through.
            opacity = if ($p.SeeThrough) { 0 } else { 100 }
            useAcrylic = $false
            'experimental.pixelShaderPath' = $p.Shader
        }
    })
    schemes = @($scheme)
} | ConvertTo-Json -Depth 5
Set-Content (Join-Path $fragment 'crt-terminal.json') $json -Encoding utf8

# --- CRT-terminal Settings, when it is here (the release zip has it) ---
$settingsExe = Join-Path $PSScriptRoot 'CRT-terminal-Settings.exe'
$hasSettings = Test-Path $settingsExe
if ($hasSettings) {
    $programs = Join-Path $env:LOCALAPPDATA 'Programs\CRT-terminal'
    New-Item -ItemType Directory -Force $programs | Out-Null
    Copy-Item $settingsExe $programs -Force
    $wsh = New-Object -ComObject WScript.Shell
    $link = $wsh.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'CRT-terminal Settings.lnk'))
    $link.TargetPath = Join-Path $programs 'CRT-terminal-Settings.exe'
    $link.Description = 'Change the look of the CRT-terminal profiles in Windows Terminal'
    $link.Save()
}

$mode = if ($Still) { ' (standing still)' } else { '' }
"Installed CRT-terminal's $($profiles.Count) profiles$mode into $fragment"
"Start Windows Terminal again and choose one of them in the dropdown, or run for example:"
"  wt -p `"CRT-terminal (Default Amber)`""
if ($hasSettings) { "Change how they look with CRT-terminal Settings, in the Start menu." }
