# CRT-terminal

The look of an old cathode tube screen in **Windows Terminal**: the curved glass, the frame, the
phosphor's glow and color, the noise, the flickering and the scanning line of
[cool-retro-term](https://github.com/Swordfish90/cool-retro-term), as a pixel shader, with all 14
of cool-retro-term's profiles.

![CRT-terminal's Default Amber profile in Windows Terminal](docs/default-amber.png)

![Six of the profiles: Default Amber, Commodore 64, Apple ][, Deep Blue, IBM VGA 8x16 and Plasma](docs/profiles.jpg)

You keep Windows Terminal itself: tabs, panes, PowerShell, WSL, ssh, its settings and its updates.
CRT-terminal only changes how the screen looks, through Windows Terminal's own setting for custom
shaders, `experimental.pixelShaderPath`.

The effects are cool-retro-term's, by **Filippo Scognamiglio**, ported from its GLSL shaders to
HLSL. CRT-terminal is not part of cool-retro-term; please report problems with it here.

## Install

Download `CRT-terminal-<version>.zip` from the
[latest release](https://github.com/em0g/CRT-terminal/releases/latest), unpack it, and in
PowerShell, in that folder:

```powershell
.\install.ps1
```

(If PowerShell won't run a script from the internet, run `Unblock-File .\install.ps1` first, or
`powershell -ExecutionPolicy Bypass -File .\install.ps1`.)

Then start Windows Terminal again and choose a profile in the dropdown next to the tabs, or start
one directly:

```powershell
wt -p "CRT-terminal (Commodore 64)"
```

| Profile | Font | |
|---|---|---|
| CRT-terminal (Default Amber) | Terminess | |
| CRT-terminal (Monochrome Green) | Departure Mono | |
| CRT-terminal (Deep Blue) | BigBlue Terminal | |
| CRT-terminal (Commodore 64) | Pet Me 64 | scanlines |
| CRT-terminal (Commodore PET) | Pet Me | scanlines |
| CRT-terminal (Apple ][) | Print Char 21 | scanlines |
| CRT-terminal (Atari 400) | Atari Classic | scanlines |
| CRT-terminal (IBM VGA 8x16) | PxPlus IBM VGA 8x16 | scanlines |
| CRT-terminal (IBM 3278 Reborn) | 3270 | nothing moves |
| CRT-terminal (Neon Cyan) | Iosevka Term | slightly transparent |
| CRT-terminal (Ghost Terminal) | JetBrains Mono | slightly transparent |
| CRT-terminal (Plasma) | Fira Code | |
| CRT-terminal (Boring) | JetBrains Mono | |
| CRT-terminal (E-Ink) | Hack | nothing moves |

To have all of them stand still, install with `-Still`:

```powershell
.\install.ps1 -Still
```

The profiles keep their names, curvature, frame, bloom and colors, but the noise, flickering,
jitter, horizontal sync and glowing line stop, and Windows Terminal draws only when the text
changes (see [Performance](#performance)). `.\install.ps1` without `-Still` brings the movement back.

`install.ps1` needs no administrator rights. It:

- copies the shaders and the icon to `%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\CRT-terminal`
  and writes the profiles and the color scheme there as a
  [fragment](https://learn.microsoft.com/windows/terminal/json-fragment-extensions), so your
  `settings.json` is not touched;
- installs the profiles' fonts for the current user, those that are not installed already;
- copies [CRT-terminal Settings](#settings) to `%LOCALAPPDATA%\Programs\CRT-terminal` and adds it
  to the Start menu.

A profile changed with CRT-terminal Settings keeps its values when you run `install.ps1` again,
and the profiles made with it stay. `.\uninstall.ps1` removes all of it: the fragment with the
profiles, the fonts that `install.ps1` installed, and CRT-terminal Settings.

Tested with Windows Terminal 1.25. The fragment points to the shaders with paths relative to its
folder, which older versions of Windows Terminal may not understand.

## Settings

**CRT-terminal Settings**, in the Start menu, is cool-retro-term's settings window for the
profiles in Windows Terminal: the same tabs (General, Terminal, Effects, Advanced) and the same
sliders. Choose a profile and change it: Windows Terminal shows each change at once, in every tab
with that profile.

![CRT-terminal Settings](docs/settings.png)

- **Save as new** makes a new Windows Terminal profile with the values shown, **Reset** puts back
  cool-retro-term's values, and **Remove** takes away a profile made here.
- **Import** and **Export** read and write cool-retro-term's profile files, so a profile moves
  between cool-retro-term and Windows Terminal both ways.
- **Exact mouse**, under Screen, makes the screen flat so that the mouse selects the text it points
  at (see below). The curvature, margin and frame size are kept for when it is off again.
- **Terminal** has the font, from the bundled fonts or those installed in Windows, its size in
  points, and the colors.
- **Advanced** has the profile's command line, whether the effects move, and the number of bloom
  samples.

Font Width, Line Spacing and Burn-In are shown but can't be changed, because Windows Terminal
can't draw them (see below). They are kept for Export.

## What is the same as cool-retro-term, and what is not

The same, with each profile's own values: the font and background colors with their contrast,
saturation and chroma, the screen curvature, the frame with its shading and the reflection of the
screen in it, the ambient light on the glass, bloom, brightness, static noise, flickering, jitter,
horizontal sync, the glowing line, RGB shift, the margin, the scanlines and the window opacity. The
scanlines fade out where a pixel of the font is less than 4 screen pixels, as in cool-retro-term
(IBM VGA 8x16 on a screen at 150 %, for example). The text is as large as in cool-retro-term:
18 points, 24 logical pixels (Monochrome Green 16.5 points, on Departure Mono's 11-pixel grid).

Different, because Windows Terminal gives a shader one picture and one pass, and draws the text
itself:

- **No burn-in.** The shader sees only the current frame, not the ones before it.
- **The bloom is approximated** with 12 samples around each pixel instead of cool-retro-term's
  full blur. It looks much the same, with a fine grain in the glow.
- **The noise is computed** instead of read from cool-retro-term's noise image; it looks the same.
- **The text is Windows Terminal's.** The pixel fonts are drawn at a whole number of logical
  pixels per font pixel (3 at 18 points for the 8-pixel fonts), so they stay sharp, and the
  scanlines follow their rows.
- **No wider fonts and no line spacing.** Commodore PET and Apple ][ draw their font 25 % wider in
  cool-retro-term, and every profile puts a tenth of a line between the lines; Windows Terminal
  draws the fonts as they are.
- **The mouse does not follow the curve.** Windows Terminal finds the text under the mouse on its
  flat grid, and a shader can't change that. The curvature, the frame and the margin draw the text
  closer to the middle, so near the top and the bottom the mouse selects text one to three rows
  away from the text it points at (Commodore PET the most); in the middle it is exact. For an exact
  mouse, turn on **Exact mouse** for the profile in CRT-terminal Settings: the screen is then flat,
  without the margin and the frame's width. Or select with the keyboard, which is always right:
  Ctrl+Shift+M starts Windows Terminal's mark mode, Shift and the arrow keys select, and Enter
  copies.

## Performance

While the effects move, Windows Terminal draws the window at the screen's refresh rate all the
time. Measured on an AMD Radeon RX 6700 XT at 144 Hz, with a 1536 × 1152 window:

| | GPU |
|---|---|
| Windows Terminal without a shader | 0.1 % |
| any shader that moves (the cost of drawing every frame) | 6.6 % |
| CRT-terminal (Default Amber), CRT-terminal (Apple ][) | 17–18 % |
| a profile installed with `-Still`, or one where nothing moves, when nothing changes | 0.2–0.3 % |

The cost grows with the window: at 2560 × 1440 Default Amber used 41 %. For a large window, a slow
graphics card or a laptop on battery, install with `-Still`, turn off **Animate the effects** for
a profile in CRT-terminal Settings, or take fewer bloom samples (**Bloom Quality** there,
`CRT_BLOOM_SAMPLES` in a profile file).

## Tuning

Each profile is a small file of values in `src`, for example `crt-commodore-64.hlsl`:

```hlsl
#define CRT_FONT_COLOR        float3(0.663, 0.655, 1.000)   // #a9a7ff
#define CRT_SCREEN_CURVATURE  0.5
#define CRT_RASTERIZATION     1
...
#include "crt-core.hlsli"
```

The values mean what they mean in cool-retro-term's settings (0 to 1), and come from its
`ApplicationSettings.qml`. CRT-terminal's own settings, with their defaults, are at the top of
`src/crt-core.hlsli` and can be set in a profile file before the `#include`:

| Setting | Default | |
|---|---|---|
| `CRT_ANIMATE` | 1 | 0 makes a still screen |
| `CRT_EXACT_MOUSE` | 0 | 1 makes a flat screen, without the margin and the frame's width, so that the mouse selects the text it points at |
| `CRT_VIRTUAL_PIXEL` | 2 | the size of a pixel of the emulated screen in logical pixels, for the scanlines and the glowing line: for a pixel font, the size of one of its pixels |
| `CRT_BLOOM_SAMPLES` | 12 | more is smoother and costs more |
| `CRT_BLOOM_RADIUS` | 10 | how far the glow reaches, in pixels |

CRT-terminal Settings sets the font, its size and `CRT_VIRTUAL_PIXEL` together. By hand, for a
profile with scanlines, `CRT_VIRTUAL_PIXEL` is the font size in pixels (points × 4/3) divided by
the font's height in its own pixels (8, or 16 for IBM VGA 8x16).

Neon Cyan and Ghost Terminal have the opacity 0 in Windows Terminal's settings. That is right: the
shader makes them only slightly transparent. Windows Terminal paints its own background at the
profile's opacity under the shader's picture, so with any other value less shows through.

Windows Terminal compiles a profile's shader when it reads its settings, and not again when the
file changes. CRT-terminal Settings writes a profile's file in the fragment folder and has Windows
Terminal compile it again at once. By hand, edit the files in `src` and run `install.ps1` again;
Windows Terminal shows the change the next time it starts. (`install.ps1` keeps the profiles
changed with CRT-terminal Settings: Reset one there to have it from `src` again.)

`tools\Test-Shader.ps1` compiles the shaders as Windows Terminal does, but stricter (warnings are
errors), and shows the compiler's messages.

## Building

`install.ps1` also works from a clone of this repository, without CRT-terminal Settings. To build
the app and the release zip, with the [.NET 10 SDK](https://dotnet.microsoft.com/download):

```powershell
.\build.ps1
```

This compiles the shaders, builds CRT-terminal Settings (in `settings`) as one exe that brings
.NET along, and writes `dist\CRT-terminal.zip`. CRT-terminal Settings is made from the settings
window of [cool-retro-term for Windows](https://github.com/em0g/cool-retro-term/tree/master/windows).

## License

GPL-3.0-or-later, as cool-retro-term: see [LICENSE](LICENSE).

- The effects and the profile values come from cool-retro-term,
  Copyright (c) 2013-2026 Filippo Scognamiglio, and so does the icon.
- The noise uses "Hash without Sine" by Dave Hoskins (MIT).
- The fonts come from cool-retro-term's fonts and keep their own licenses: see
  [fonts/README.md](fonts/README.md).
