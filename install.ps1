# Installs CRT-terminal for the current user: Windows Terminal profiles with the look of
# cool-retro-term's profiles, their color scheme, and their fonts. Nothing needs administrator rights.
#
#   .\install.ps1           the profiles as in cool-retro-term, with noise, flickering and the rest
#   .\install.ps1 -Still    the same profiles standing still: Windows Terminal then draws only when
#                           the text changes, which saves the graphics card (run it again without
#                           -Still to go back)
#
# What it does:
#  - copies the shaders and the icon into Windows Terminal's fragment folder,
#      %LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\CRT-terminal
#  - writes crt-terminal.json there: the profiles, named "CRT-terminal (<profile>)", and the color
#    scheme "CRT-terminal" (Windows Terminal reads fragments by itself; settings.json is not touched)
#  - installs the fonts the profiles use for the current user, those that are not installed, and
#    notes them in installed-fonts.txt there, for uninstall.ps1
#
# Windows Terminal shows the profiles in its dropdown the next time it starts.
# .\uninstall.ps1 takes it all away again.
param([switch]$Still)
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'src'
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\CRT-terminal'

# cool-retro-term's profiles: the shader with the profile's values (in src), the font and its size
# in points. SeeThrough: the profile is slightly transparent in cool-retro-term (CRT_WINDOW_OPACITY in
# its shader), which needs the profile's opacity at 0 in Windows Terminal (see below).
$profiles = @(
    @{ Name = 'Default Amber';    Shader = 'crt-default-amber.hlsl';    Face = 'Terminess Nerd Font Mono';      Font = 'terminus\TerminessNerdFontMono-Regular.ttf';             Size = 18 }
    @{ Name = 'Monochrome Green'; Shader = 'crt-monochrome-green.hlsl'; Face = 'DepartureMono Nerd Font Mono';  Font = 'departure-mono\DepartureMonoNerdFontMono-Regular.otf';   Size = 16.5 }
    @{ Name = 'Deep Blue';        Shader = 'crt-deep-blue.hlsl';        Face = 'BigBlueTerm437 Nerd Font Mono'; Font = 'bigblue-terminal\BigBlueTerm437NerdFontMono-Regular.ttf'; Size = 18 }
    @{ Name = 'Commodore 64';     Shader = 'crt-commodore-64.hlsl';     Face = 'Pet Me 64';                     Font = 'pet-me\PetMe64.ttf';                                     Size = 18 }
    @{ Name = 'Commodore PET';    Shader = 'crt-commodore-pet.hlsl';    Face = 'Pet Me';                        Font = 'pet-me\PetMe.ttf';                                       Size = 18 }
    @{ Name = 'Apple ][';         Shader = 'crt-apple-ii.hlsl';         Face = 'Print Char 21';                 Font = 'apple2\PrintChar21.ttf';                                 Size = 18 }
    @{ Name = 'Atari 400';        Shader = 'crt-atari-400.hlsl';        Face = 'Atari Classic Chunky';          Font = 'atari-400-800\AtariClassic-Regular.ttf';                 Size = 18 }
    @{ Name = 'IBM VGA 8x16';     Shader = 'crt-ibm-vga-8x16.hlsl';     Face = 'PxPlus IBM VGA 8x16';           Font = 'oldschool-pc-fonts\PxPlus_IBM_VGA_8x16.ttf';            Size = 18 }
    @{ Name = 'IBM 3278 Reborn';  Shader = 'crt-ibm-3278-reborn.hlsl';  Face = '3270 Nerd Font Mono';           Font = 'ibm-3278\3270NerdFontMono-Regular.ttf';                 Size = 18 }
    @{ Name = 'Neon Cyan';        Shader = 'crt-neon-cyan.hlsl';        Face = 'IosevkaTerm Nerd Font Mono';    Font = 'iosevka\IosevkaTermNerdFontMono-Regular.ttf';           Size = 18; SeeThrough = $true }
    @{ Name = 'Ghost Terminal';   Shader = 'crt-ghost-terminal.hlsl';   Face = 'JetBrainsMono Nerd Font Mono';  Font = 'jetbrains-mono\JetBrainsMonoNerdFontMono-Regular.ttf';  Size = 18; SeeThrough = $true }
    @{ Name = 'Plasma';           Shader = 'crt-plasma.hlsl';           Face = 'FiraCode Nerd Font Mono';       Font = 'fira-code\FiraCodeNerdFontMono-Regular.ttf';            Size = 18 }
    @{ Name = 'Boring';           Shader = 'crt-boring.hlsl';           Face = 'JetBrainsMono Nerd Font Mono';  Font = 'jetbrains-mono\JetBrainsMonoNerdFontMono-Regular.ttf';  Size = 18 }
    @{ Name = 'E-Ink';            Shader = 'crt-e-ink.hlsl';            Face = 'Hack Nerd Font Mono';           Font = 'hack\HackNerdFontMono-Regular.ttf';                     Size = 18 }
)

# --- the shaders and the icon ---
New-Item -ItemType Directory -Force $fragment | Out-Null
Get-ChildItem $fragment -Filter '*.hlsl' | Remove-Item -Force
Copy-Item (Join-Path $src '*.hlsl'), (Join-Path $src '*.hlsli'), (Join-Path $src 'crt-terminal.png') $fragment -Force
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
foreach ($p in $profiles) {
    $file = Join-Path $PSScriptRoot "fonts\$($p.Font)"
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
    New-ItemProperty $userKey -Name "$($p.Face) ($kind)" -Value $target -PropertyType String -Force | Out-Null
    [void][CrtTerminal.Fonts]::AddFontResource($target)
    $ours += $leaf
    $registered += $leaf
    $added++
    "Installed the font $($p.Face) for this user."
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
    '$help' = 'Made by CRT-terminal''s install.ps1; uninstall.ps1 removes it.'
    profiles = @(foreach ($p in $profiles) {
        [ordered]@{
            name = "CRT-terminal ($($p.Name))"
            commandline = $shell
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

$mode = if ($Still) { ' (standing still)' } else { '' }
"Installed CRT-terminal's $($profiles.Count) profiles$mode into $fragment"
"Start Windows Terminal again and choose one of them in the dropdown, or run for example:"
"  wt -p `"CRT-terminal (Default Amber)`""
