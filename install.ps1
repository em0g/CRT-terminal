# Installs CRT-terminal for the current user: a Windows Terminal profile with cool-retro-term's
# look, its color scheme, and the font. Nothing needs administrator rights.
#
#   .\install.ps1
#
# What it does:
#  - copies the shaders and the icon into Windows Terminal's fragment folder,
#      %LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\CRT-terminal
#  - writes crt-terminal.json there: the profiles "CRT-terminal (Default Amber)" and
#    "CRT-terminal (Default Amber, still)", and the color scheme "CRT-terminal" (Windows Terminal
#    reads fragments by itself; settings.json is not touched)
#  - installs the font Terminess Nerd Font Mono for the current user, if it is not installed
#
# Windows Terminal shows the new profile in its dropdown the next time it starts.
# .\uninstall.ps1 takes it all away again.
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'src'
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\CRT-terminal'

# --- the shaders and the icon ---
New-Item -ItemType Directory -Force $fragment | Out-Null
Copy-Item (Join-Path $src '*.hlsl'), (Join-Path $src '*.hlsli'), (Join-Path $src 'crt-terminal.png') $fragment -Force

# --- the font, for this user ---
$fontFamily = 'Terminess Nerd Font Mono'
$fontFile = Join-Path $PSScriptRoot 'fonts\terminus\TerminessNerdFontMono-Regular.ttf'
$userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$fontValue = "$fontFamily (TrueType)"
$userKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$installed = @($userKey, 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts') | Where-Object {
    (Get-ItemProperty $_ -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains $fontValue
}
if (-not $installed) {
    New-Item -ItemType Directory -Force $userFonts | Out-Null
    $target = Join-Path $userFonts (Split-Path $fontFile -Leaf)
    Copy-Item $fontFile $target -Force
    if (-not (Test-Path $userKey)) { New-Item $userKey -Force | Out-Null }
    New-ItemProperty $userKey -Name $fontValue -Value $target -PropertyType String -Force | Out-Null
    Add-Type -Namespace CrtTerminal -Name Fonts -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string file);
[DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint msg, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);
'@
    [void][CrtTerminal.Fonts]::AddFontResource($target)
    $r = [IntPtr]::Zero
    [void][CrtTerminal.Fonts]::SendMessageTimeout([IntPtr]0xffff, 0x001D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)   # WM_FONTCHANGE
    "Installed the font $fontFamily for this user."
}

# --- the profile and the color scheme ---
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

function New-CrtProfile([string]$name, [string]$shader) {
    [ordered]@{
        name = "CRT-terminal ($name)"
        commandline = $shell
        startingDirectory = '%USERPROFILE%'
        icon = 'crt-terminal.png'
        colorScheme = 'CRT-terminal'
        font = [ordered]@{ face = $fontFamily; size = 14 }
        padding = '0'
        cursorShape = 'filledBox'
        scrollbarState = 'hidden'
        opacity = 100
        useAcrylic = $false
        'experimental.pixelShaderPath' = $shader
    }
}

$json = [ordered]@{
    '$help' = 'Made by CRT-terminal''s install.ps1; uninstall.ps1 removes it.'
    profiles = @(
        New-CrtProfile 'Default Amber' 'crt-default-amber.hlsl'
        New-CrtProfile 'Default Amber, still' 'crt-default-amber-still.hlsl'
    )
    schemes = @($scheme)
} | ConvertTo-Json -Depth 5
Set-Content (Join-Path $fragment 'crt-terminal.json') $json -Encoding utf8

"Installed CRT-terminal into $fragment"
"Start Windows Terminal again and choose 'CRT-terminal (Default Amber)' in the dropdown, or run:"
"  wt -p `"CRT-terminal (Default Amber)`""
