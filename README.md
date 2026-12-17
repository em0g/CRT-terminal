# CRT-terminal

The look of an old cathode tube screen in **Windows Terminal**: the curved glass, the frame, the
phosphor's glow and color, the noise, the flickering and the scanning line of
[cool-retro-term](https://github.com/Swordfish90/cool-retro-term), as a pixel shader.

![CRT-terminal's Default Amber profile in Windows Terminal](docs/default-amber.png)

You keep Windows Terminal itself: tabs, panes, PowerShell, WSL, ssh, its settings and its updates.
CRT-terminal only changes how the screen looks, through Windows Terminal's own setting for custom
shaders, `experimental.pixelShaderPath`.

The effects are cool-retro-term's, by **Filippo Scognamiglio**, ported from its GLSL shaders to
HLSL. CRT-terminal is not part of cool-retro-term; please report problems with it here.

## Install

In PowerShell, in this folder:

```powershell
.\install.ps1
```

Then start Windows Terminal again and choose a profile in the dropdown next to the tabs:

| Profile | |
|---|---|
| **CRT-terminal (Default Amber)** | cool-retro-term's Default Amber, with everything moving: noise, flickering, jitter, horizontal sync and the glowing line |
| **CRT-terminal (Default Amber, still)** | the same screen standing still: Windows Terminal then draws only when the text changes |

or start one directly:

```powershell
wt -p "CRT-terminal (Default Amber)"
```

`install.ps1` needs no administrator rights. It:

- copies the shaders and the icon to `%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\CRT-terminal`
  and writes the profiles and the color scheme there as a
  [fragment](https://learn.microsoft.com/windows/terminal/json-fragment-extensions), so your
  `settings.json` is not touched;
- installs the font Terminess Nerd Font Mono for the current user, if it is not installed.

`.\uninstall.ps1` removes both again.

Tested with Windows Terminal 1.25. The fragment points to the shaders with paths relative to its
folder, which older versions of Windows Terminal may not understand.

## What is the same as cool-retro-term, and what is not

The same, with Default Amber's own values: the font and background colors with their contrast,
saturation and chroma, the screen curvature, the frame with its shading and the reflection of the
screen in it, the ambient light on the glass, bloom, brightness, static noise, flickering, jitter,
horizontal sync and the glowing line. The rasterization modes (scanlines, pixels, sub-pixels) are
ported too; Default Amber does not use them, and they have so far only been compiled, not seen.

Different, because Windows Terminal gives a shader one picture and one pass:

- **No burn-in.** The shader sees only the current frame, not the ones before it.
- **The bloom is approximated** with 12 samples around each pixel instead of cool-retro-term's
  full blur. It looks much the same, with a fine grain in the glow.
- **The noise is computed** instead of read from cool-retro-term's noise image; it looks the same.
- **The text is Windows Terminal's.** It is drawn sharp at the font size you choose, where
  cool-retro-term draws its low-resolution fonts small and magnifies them.
- **The mouse does not follow the curve.** Windows Terminal maps clicks to the flat grid, so near
  the edges a click lands a little off from where the curved text appears; in the middle it is
  exact. The margin around the text adds to this near the edges (`CRT_MARGIN`).

## Performance

While the effects move, Windows Terminal draws the window at the screen's refresh rate all the
time. Measured on an AMD Radeon RX 6700 XT at 144 Hz, with a 1536 × 1152 window:

| | GPU |
|---|---|
| Windows Terminal without a shader | 0.1 % |
| any shader that moves (the cost of drawing every frame) | 6.6 % |
| CRT-terminal (Default Amber) | 17 % |
| CRT-terminal (Default Amber, still), when nothing changes | 0.3 % |

The cost grows with the window: at 2560 × 1440 Default Amber used 41 %. For a large window, a slow
graphics card or a laptop on battery, use the still profile, or take fewer bloom samples
(`CRT_BLOOM_SAMPLES`).

## Tuning

Each profile is a small file of values in `src`, for example `crt-default-amber.hlsl`:

```hlsl
#define CRT_FONT_COLOR        float3(1.000, 0.506, 0.000)   // #ff8100
#define CRT_SCREEN_CURVATURE  0.2
#define CRT_BLOOM             0.6
...
#include "crt-core.hlsli"
```

The values mean what they mean in cool-retro-term's settings (0 to 1). CRT-terminal's own settings,
with their defaults, are at the top of `src/crt-core.hlsli` and can be set in a profile file before
the `#include`:

| Setting | Default | |
|---|---|---|
| `CRT_ANIMATE` | 1 | 0 makes a still screen |
| `CRT_MARGIN` | 0.02 | space between the text and the glass, as a share of each side |
| `CRT_BLOOM_SAMPLES` | 12 | more is smoother and costs more |
| `CRT_BLOOM_RADIUS` | 10 | how far the glow reaches, in pixels |
| `CRT_VIRTUAL_PIXEL` | 2 | the size of a pixel of the emulated screen, for the scanlines and the glowing line |

Windows Terminal reloads a shader when its file changes, so a change in the installed copy in the
fragment folder shows at once. To change the installed profiles, edit the files in `src` and run
`install.ps1` again.

`tools\Test-Shader.ps1` compiles the shaders as Windows Terminal does, but stricter (warnings are
errors), and shows the compiler's messages.

## License

GPL-3.0-or-later, as cool-retro-term: see [LICENSE](LICENSE).

- The effects and the profile values come from cool-retro-term,
  Copyright (c) 2013-2026 Filippo Scognamiglio, and so does the icon.
- The noise uses "Hash without Sine" by Dave Hoskins (MIT).
- The font Terminess Nerd Font Mono, from cool-retro-term's fonts, keeps its own license:
  [fonts/terminus/LICENSE-Terminess.txt](fonts/terminus/LICENSE-Terminess.txt).
